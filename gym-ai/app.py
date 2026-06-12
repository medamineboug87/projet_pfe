# app.py — Serveur web IA pour Smart Gym
# Rôle : recevoir les données d'un membre depuis Java,
#         appliquer les modèles ML, retourner la prédiction en JSON
# Démarrage : python app.py  →  écoute sur http://0.0.0.0:5001

# ─────────────────────────────────────────────
# IMPORTATION DES BIBLIOTHÈQUES
# fastapi   : framework pour créer les endpoints HTTP (routes /predict_fatigue etc.)
# pydantic  : valide et structure les données reçues en JSON
# joblib    : charge les modèles .pkl sauvegardés par train.py
# pandas    : construit le tableau de features avant prédiction
# yaml      : lit le fichier multipliers.yml
# subprocess: lance train.py en arrière-plan pour le réentraînement
# ─────────────────────────────────────────────
from fastapi import FastAPI, HTTPException, BackgroundTasks
from pydantic import BaseModel, Field
from typing import Optional, List, Dict, Any
import joblib
import numpy as np
import pandas as pd
import os
import logging
import json
import yaml
import subprocess
import sys
from datetime import datetime
from pathlib import Path

# Configuration du système de logs : affiche les messages INFO, WARNING, ERROR dans le terminal
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("ai-api")

# Création de l'application FastAPI — c'est le serveur web
app = FastAPI(title="Smart Gym AI API", version="4.1")

# Dossier où sont stockés les fichiers JSON des feedbacks de coachs
# mkdir : crée le dossier s'il n'existe pas encore
RETRAIN_DATA_DIR = Path("retrain_data")
RETRAIN_DATA_DIR.mkdir(exist_ok=True)


# ══════════════════════════════════════════════════════════════
# CHARGEMENT DES MULTIPLICATEURS DEPUIS multipliers.yml
# Les multiplicateurs ajustent le score du modèle ML APRÈS prédiction
# selon le profil du membre (niveau, sommeil, stress, repos)
# Si le fichier yml est absent on utilise les valeurs par défaut ci-dessous
# ══════════════════════════════════════════════════════════════

CONFIG_PATH = Path("config/multipliers.yml")

# Valeurs par défaut utilisées si multipliers.yml est introuvable
DEFAULT_CONFIG = {
    "fatigue_level_multiplier": {
        "BEGINNER": 1.4,      # débutant ressent plus la fatigue
        "INTERMEDIATE": 1.15,
        "ADVANCED": 1.0,
        "ATHLETE": 0.85       # athlète récupère plus vite
    },
    "injury_level_multiplier": {
        "BEGINNER": 1.5,
        "INTERMEDIATE": 1.2,
        "ADVANCED": 1.0,
        "ATHLETE": 0.9
    },
    "sleep_multiplier": {
        "poor": 1.3,      # moins de 6h → risque plus élevé
        "moderate": 1.15, # 6 à 7h
        "good": 1.0       # 7h et plus → pas d'impact
    },
    "stress_multiplier": {
        "high": 1.25,     # stress >= 7/10
        "moderate": 1.1,  # stress 5-6/10
        "low": 1.0        # stress <= 4/10
    },
    "rest_multiplier": {
        "very_short": 1.25, # moins de 45 secondes entre séries
        "short": 1.15,      # 45 à 59 secondes
        "moderate": 1.05,   # 60 à 89 secondes
        "adequate": 1.0     # 90 secondes et plus
    }
}

# Tentative de lecture du fichier yml
# Si succès → on utilise les valeurs du fichier
# Si échec  → on utilise DEFAULT_CONFIG sans arrêter le serveur
try:
    with open(CONFIG_PATH, "r") as f:
        config = yaml.safe_load(f)
        FATIGUE_LEVEL_MULTIPLIER = config.get("fatigue_level_multiplier", DEFAULT_CONFIG["fatigue_level_multiplier"])
        INJURY_LEVEL_MULTIPLIER  = config.get("injury_level_multiplier",  DEFAULT_CONFIG["injury_level_multiplier"])
        SLEEP_MULTIPLIER         = config.get("sleep_multiplier",         DEFAULT_CONFIG["sleep_multiplier"])
        STRESS_MULTIPLIER        = config.get("stress_multiplier",        DEFAULT_CONFIG["stress_multiplier"])
        REST_MULTIPLIER          = config.get("rest_multiplier",          DEFAULT_CONFIG["rest_multiplier"])
        logger.info("✅ Configuration chargée depuis config/multipliers.yml")
except Exception as e:
    logger.warning(f"⚠️ Impossible de charger multipliers.yml, valeurs par défaut: {e}")
    FATIGUE_LEVEL_MULTIPLIER = DEFAULT_CONFIG["fatigue_level_multiplier"]
    INJURY_LEVEL_MULTIPLIER  = DEFAULT_CONFIG["injury_level_multiplier"]
    SLEEP_MULTIPLIER         = DEFAULT_CONFIG["sleep_multiplier"]
    STRESS_MULTIPLIER        = DEFAULT_CONFIG["stress_multiplier"]
    REST_MULTIPLIER          = DEFAULT_CONFIG["rest_multiplier"]


# ══════════════════════════════════════════════════════════════
# CHARGEMENT DES MODÈLES .PKL AU DÉMARRAGE DU SERVEUR
# Les modèles sont chargés une seule fois en mémoire
# Chaque requête utilise ensuite ce modèle déjà chargé → réponse rapide
# Si un modèle est absent → il est mis à None → fallback heuristique Java
# ══════════════════════════════════════════════════════════════

# Flag global : True si le scaler blessure est absent (modèle blessure inutilisable)
INJURY_SCALER_MISSING = False

# Chargement du modèle fatigue (200 arbres de décision pour prédire la fatigue)
try:
    fatigue_model = joblib.load("model/fatigue_model.pkl")
    logger.info("✅ Modèle fatigue chargé")
except Exception as e:
    fatigue_model = None
    logger.error(f"❌ Erreur chargement modèle fatigue: {e}")

# Chargement du modèle blessure (200 arbres pour prédire le risque de blessure)
try:
    injury_model = joblib.load("model/injury_model.pkl")
    logger.info("✅ Modèle blessure chargé")
except Exception as e:
    injury_model = None
    logger.error(f"❌ Erreur chargement modèle blessure: {e}")

# Chargement du scaler blessure : normalisation apprise pendant train.py
# Obligatoire pour blessure car les features ont des échelles très différentes
try:
    injury_scaler = joblib.load("model/injury_scaler.pkl")
    logger.info("✅ Scaler blessure chargé")
except Exception as e:
    injury_scaler = None
    INJURY_SCALER_MISSING = True
    logger.warning(f"⚠️ Scaler blessure non trouvé: {e}")


# ══════════════════════════════════════════════════════════════
# VÉRIFICATION DE COMPATIBILITÉ DES MODÈLES
# On vérifie que les modèles chargés ont bien été entraînés
# avec les mêmes features qu'on attend aujourd'hui
# Si une feature est manquante → le modèle est désactivé
# ══════════════════════════════════════════════════════════════

# Vérification du modèle fatigue : TotalDuration doit être présent
# Si absent → modèle ancien entraîné sans cette feature → désactivé
try:
    fatigue_features_loaded = joblib.load("model/fatigue_features.pkl")
    if "TotalDuration" not in fatigue_features_loaded:
        logger.warning("⚠️ Modèle fatigue entraîné SANS TotalDuration — relancez train.py")
        fatigue_model = None
    else:
        logger.info("✅ Modèle fatigue compatible (TotalDuration présent)")
except FileNotFoundError:
    logger.warning("⚠️ fatigue_features.pkl non trouvé — impossible de vérifier la compatibilité")
except Exception as e:
    logger.warning(f"⚠️ Erreur vérification compatibilité modèle fatigue: {e}")

# Vérification du modèle blessure : toutes les 14 features attendues doivent être présentes
# Si ACL_Risk_Score est présent → modèle très ancien → désactivé
try:
    injury_features_loaded = joblib.load("model/injury_features.pkl")
    expected_injury_features = [
        "Age", "Training_Intensity", "Training_Hours_Per_Week", "Recovery_Days_Per_Week",
        "Fatigue_Score", "Load_Balance_Score", "WeightLiftedNorm",
        "HasCardio", "CardioDuration", "CardioIntensity", "MuscleRiskScore",
        "SessionsPerWeek", "Gender", "BMI",
    ]
    if "ACL_Risk_Score" in injury_features_loaded:
        logger.warning("⚠️ Modèle blessure obsolète (ACL_Risk_Score) — relancez train.py")
        injury_model = None
        INJURY_SCALER_MISSING = True
    elif missing_features := [f for f in expected_injury_features if f not in injury_features_loaded]:
        logger.warning(f"⚠️ Modèle blessure manque des features: {missing_features} — relancez train.py")
        injury_model = None
        INJURY_SCALER_MISSING = True
    else:
        logger.info("✅ Modèle blessure compatible")
except FileNotFoundError:
    logger.warning("⚠️ injury_features.pkl non trouvé — impossible de vérifier la compatibilité")
except Exception as e:
    logger.warning(f"⚠️ Erreur vérification compatibilité modèle blessure: {e}")


# ══════════════════════════════════════════════════════════════
# LISTE DES FEATURES DES MODÈLES ML
# Ces listes définissent l'ordre exact des colonnes passées au modèle
# Elles doivent être identiques à celles de train.py
# ══════════════════════════════════════════════════════════════

# 12 features pour le modèle fatigue — même ordre que dans train.py
FATIGUE_FEATURES = [
    "Duration",
    "TotalDuration",
    "BMI",
    "Age",
    "Gender",
    "WeightLifted",
    "Intensity",
    "HasCardio",
    "CardioDurationMinutes",
    "CardioIntensity",
    "MuscleRiskScore",
    "RecoveryDaysPerWeek",
]

# 14 features pour le modèle blessure — même ordre que dans train.py
INJURY_FEATURES = [
    "Age",
    "Training_Intensity",
    "Training_Hours_Per_Week",
    "Recovery_Days_Per_Week",
    "Fatigue_Score",
    "Load_Balance_Score",
    "WeightLiftedNorm",
    "HasCardio",
    "CardioDuration",
    "CardioIntensity",
    "MuscleRiskScore",
    "SessionsPerWeek",
    "Gender",
    "BMI",
]


# ══════════════════════════════════════════════════════════════
# SCHÉMAS DE VALIDATION DES DONNÉES REÇUES (Pydantic)
# Ces classes définissent exactement ce que Java doit envoyer
# Pydantic vérifie automatiquement les types et valeurs obligatoires
# Les champs Optional ont une valeur par défaut si Java ne les envoie pas
# ══════════════════════════════════════════════════════════════

# Données reçues pour une prédiction de fatigue
class FatigueInput(BaseModel):
    age: int
    bmi: float
    gender: int                                      # 1=homme 0=femme
    duration: float                                  # durée séance en minutes
    weightLifted: float                              # poids moyen soulevé en kg
    intensity: Optional[float] = 5.0                # intensité 1-10
    recoveryDaysPerWeek: Optional[int] = 2           # jours de repos cette semaine
    hasCardio: Optional[int] = 0                     # 1 si cardio dans la séance
    cardioDurationMinutes: Optional[float] = 0.0    # durée du cardio en minutes
    cardioIntensity: Optional[float] = 0.0           # intensité du cardio
    muscleRiskScore: Optional[float] = 1.0           # score de risque musculaire
    totalDuration: Optional[float] = None            # si None → calculé depuis duration + cardio
    fitnessLevel: Optional[str] = "BEGINNER"         # niveau du membre → multiplicateur
    avgSleepHours: Optional[float] = 7.0             # heures de sommeil → multiplicateur
    stressLevel: Optional[int] = 5                   # stress 1-10 → multiplicateur
    painLevel: Optional[int] = Field(0, ge=0, le=10) # douleur 0-10 → multiplicateur
    avgRestSeconds: Optional[float] = 90.0           # repos moyen entre séries → multiplicateur


# Données reçues pour une prédiction de blessure
class InjuryInput(BaseModel):
    Age: int
    Training_Intensity: float
    Training_Hours_Per_Week: float
    Recovery_Days_Per_Week: float
    Fatigue_Score: float
    Load_Balance_Score: float
    WeightLiftedNorm: Optional[float] = 50.0
    SessionsPerWeek: Optional[float] = 3.0
    HasCardio: Optional[int] = 0
    CardioDuration: Optional[float] = 0.0
    CardioIntensity: Optional[float] = 0.0
    MuscleRiskScore: Optional[float] = 1.0
    Gender: Optional[int] = 1
    BMI: Optional[float] = 22.5
    fitnessLevel: Optional[str] = "BEGINNER"
    avgSleepHours: Optional[float] = 7.0
    stressLevel: Optional[int] = 5
    avgRestSeconds: Optional[float] = 90.0


# Données reçues pour déclencher un réentraînement
class RetrainData(BaseModel):
    totalSamples: int
    readyToRetrain: bool
    minimumRequired: int
    data: List[Dict[str, Any]]
    message: str


# ══════════════════════════════════════════════════════════════
# FONCTIONS DE CALCUL DES MULTIPLICATEURS
# Chaque fonction prend une valeur brute et retourne un coefficient
# Ce coefficient est multiplié au score ML pour personnaliser la prédiction
# Un coefficient > 1 augmente le risque, < 1 le diminue
# ══════════════════════════════════════════════════════════════

# Multiplicateur selon les heures de sommeil
# Moins on dort, plus le risque de fatigue/blessure augmente
def get_sleep_multiplier(sleep_hours: float) -> float:
    if sleep_hours < 6.0:
        return SLEEP_MULTIPLIER["poor"]     # 1.3 → risque augmenté de 30%
    elif sleep_hours < 7.0:
        return SLEEP_MULTIPLIER["moderate"] # 1.15
    return SLEEP_MULTIPLIER["good"]         # 1.0 → pas d'impact


# Multiplicateur selon le niveau de stress déclaré (1-10)
def get_stress_multiplier(stress_level: int) -> float:
    if stress_level >= 7:
        return STRESS_MULTIPLIER["high"]     # 1.25
    elif stress_level >= 5:
        return STRESS_MULTIPLIER["moderate"] # 1.1
    return STRESS_MULTIPLIER["low"]          # 1.0


# Multiplicateur selon le niveau de fitness pour la fatigue
# Un débutant se fatigue plus vite qu'un athlète
def get_fatigue_level_multiplier(level: str) -> float:
    return FATIGUE_LEVEL_MULTIPLIER.get(level.upper(), 1.0)


# Multiplicateur selon le niveau de fitness pour les blessures
def get_injury_level_multiplier(level: str) -> float:
    return INJURY_LEVEL_MULTIPLIER.get(level.upper(), 1.0)


# Multiplicateur selon le niveau de douleur déclaré (0-10)
# Douleur > 3 → augmentation progressive du score de risque
def get_pain_multiplier(pain_level: int) -> float:
    if pain_level > 3:
        return 1.0 + (pain_level / 20.0) # ex: douleur=8 → 1.0+0.4 = 1.4
    return 1.0


# Multiplicateur selon le temps de repos moyen entre les séries
# Repos court → muscles moins récupérés → risque plus élevé
def get_rest_multiplier(avg_rest_seconds: float) -> float:
    if avg_rest_seconds < 45:
        return REST_MULTIPLIER["very_short"] # 1.25
    if avg_rest_seconds < 60:
        return REST_MULTIPLIER["short"]      # 1.15
    if avg_rest_seconds < 90:
        return REST_MULTIPLIER["moderate"]   # 1.05
    return REST_MULTIPLIER["adequate"]       # 1.0


# ══════════════════════════════════════════════════════════════
# RÉENTRAÎNEMENT EN ARRIÈRE-PLAN
# Cette fonction est lancée dans un thread séparé
# Elle appelle train.py en ligne de commande avec les feedbacks
# Après succès elle recharge les nouveaux modèles en mémoire
# ══════════════════════════════════════════════════════════════

def _retrain_models():
    logger.info("🔄 Démarrage du réentraînement réel...")
    try:
        # Lance train.py --retrain --use-feedback dans un sous-processus
        # timeout=300 : si ça dure plus de 5 minutes → erreur
        result = subprocess.run(
            [sys.executable, "train.py", "--retrain", "--use-feedback"],
            capture_output=True, text=True, timeout=300
        )
        if result.returncode == 0:
            logger.info("✅ Réentraînement terminé avec succès")
            # Rechargement des nouveaux modèles en mémoire sans redémarrer le serveur
            global fatigue_model, injury_model, injury_scaler, INJURY_SCALER_MISSING
            try:
                fatigue_model  = joblib.load("model/fatigue_model.pkl")
                injury_model   = joblib.load("model/injury_model.pkl")
                injury_scaler  = joblib.load("model/injury_scaler.pkl")
                INJURY_SCALER_MISSING = False
                logger.info("✅ Modèles rechargés après réentraînement")
            except Exception as e:
                logger.error(f"❌ Erreur rechargement modèles: {e}")
        else:
            logger.error(f"❌ Échec réentraînement: {result.stderr}")
    except subprocess.TimeoutExpired:
        logger.error("❌ Réentraînement trop long (timeout 5 min)")
    except Exception as e:
        logger.error(f"❌ Erreur lors du réentraînement: {e}")


# ══════════════════════════════════════════════════════════════
# ENDPOINTS — ROUTES HTTP DU SERVEUR
# ══════════════════════════════════════════════════════════════

# GET /health — vérifier que le serveur et les modèles sont opérationnels
# Java appelle cet endpoint au démarrage pour s'assurer que l'IA répond
@app.get("/health")
def health():
    return {
        "status": "ok",
        "version": "4.1",
        "models": {
            "fatigue": fatigue_model is not None,
            "injury":  injury_model  is not None,
        },
        "scaler_available": not INJURY_SCALER_MISSING,
        "features": {
            "fatigue": FATIGUE_FEATURES,
            "injury":  INJURY_FEATURES,
        },
        "multipliers": {
            "fatigue_level": FATIGUE_LEVEL_MULTIPLIER,
            "injury_level":  INJURY_LEVEL_MULTIPLIER,
            "sleep":         SLEEP_MULTIPLIER,
            "stress":        STRESS_MULTIPLIER,
            "rest":          REST_MULTIPLIER,
        },
        "timestamp": datetime.now().isoformat(),
    }


# POST /predict_fatigue — prédire si un membre est fatigué
# Java envoie un JSON avec les données de la séance
# On retourne le label ("fatigué"/"normal") et le score de confiance
@app.post("/predict_fatigue")
def predict_fatigue(data: FatigueInput):
    # Si le modèle n'est pas chargé → erreur 503 (service indisponible)
    if fatigue_model is None:
        raise HTTPException(status_code=503, detail="Modèle fatigue non disponible")

    logger.info(
        f"📥 Fatigue — level={data.fitnessLevel} | sleep={data.avgSleepHours}h "
        f"| stress={data.stressLevel}/10 | pain={data.painLevel}/10"
    )

    try:
        # Calcul de la durée totale : utilisée si Java ne l'envoie pas explicitement
        total_duration = (
            data.totalDuration
            if data.totalDuration is not None
            else data.duration + (data.cardioDurationMinutes or 0.0)
        )

        # Construction du tableau de features dans l'ordre exact attendu par le modèle
        # Cet ordre doit correspondre à FATIGUE_FEATURES de train.py
        features = pd.DataFrame([{
            "Duration":              data.duration,
            "TotalDuration":         total_duration,
            "BMI":                   data.bmi,
            "Age":                   data.age,
            "Gender":                data.gender,
            "WeightLifted":          data.weightLifted,
            "Intensity":             data.intensity,
            "HasCardio":             data.hasCardio,
            "CardioDurationMinutes": data.cardioDurationMinutes,
            "CardioIntensity":       data.cardioIntensity,
            "MuscleRiskScore":       data.muscleRiskScore,
            "RecoveryDaysPerWeek":   data.recoveryDaysPerWeek,
        }])

        # Réordonnancement des colonnes selon FATIGUE_FEATURES (sécurité)
        features = features[FATIGUE_FEATURES]

        # Prédiction ML : les 200 arbres votent
        # predict       → 0 ou 1 (classe gagnante)
        # predict_proba → [proba_normal, proba_fatigué] ex: [0.32, 0.68]
        prediction         = fatigue_model.predict(features)
        proba              = fatigue_model.predict_proba(features)
        base_confidence    = float(proba.max())           # score du gagnant
        base_fatigue_score = float(proba[0][1]) if proba.shape[1] > 1 else base_confidence

        # Récupération de chaque multiplicateur selon le profil du membre
        level_multi  = get_fatigue_level_multiplier(data.fitnessLevel)
        sleep_multi  = get_sleep_multiplier(data.avgSleepHours)
        stress_multi = get_stress_multiplier(data.stressLevel)
        pain_multi   = get_pain_multiplier(data.painLevel)
        rest_multi   = get_rest_multiplier(data.avgRestSeconds or 90.0)

        # Application de tous les multiplicateurs sur le score brut du modèle
        # Score ajusté = score ML × niveau × sommeil × stress × douleur × repos
        # min/max : garde le score entre 0.0 et 1.0
        adjusted_score = (
            base_fatigue_score
            * level_multi
            * sleep_multi
            * stress_multi
            * pain_multi
            * rest_multi
        )
        adjusted_score = min(1.0, max(0.0, adjusted_score))

        # Décision finale : score > 0.6 → fatigué, sinon normal
        is_fatigued = adjusted_score > 0.6

        # Retour du résultat à Java sous forme de JSON
        # Les clés en double (proba_fatigued / probaFatigued) gèrent snake_case et camelCase
        return {
            "fatigue":        1 if is_fatigued else 0,
            "label":          "fatigué" if is_fatigued else "normal",
            "confidence":     round(base_confidence, 2),
            "proba_fatigued": round(adjusted_score, 2),
            "probaFatigued":  round(adjusted_score, 2),
            "fatigueScore":   round(adjusted_score * 10, 1),
            "source":         "MODEL",
            "totalDurationUsed": round(total_duration, 1),
            "multipliers_applied": {
                "level":       level_multi,
                "sleep":       sleep_multi,
                "stress":      stress_multi,
                "pain":        pain_multi,
                "rest":        rest_multi,
                "final_score": round(adjusted_score, 3),
            },
        }

    except Exception as e:
        logger.error(f"❌ Erreur fatigue: {str(e)}")
        raise HTTPException(status_code=500, detail=f"Fatigue prediction error: {str(e)}")


# POST /predict_injury — prédire le risque de blessure d'un membre
# Retourne un label sur 3 niveaux : "risque faible" / "risque modéré" / "risque élevé"
@app.post("/predict_injury")
def predict_injury(data: InjuryInput):
    if injury_model is None:
        raise HTTPException(status_code=503, detail="Modèle blessure non disponible")

    logger.info(
        f"📥 Injury — level={data.fitnessLevel} | sleep={data.avgSleepHours}h "
        f"| stress={data.stressLevel}/10 | load={data.Load_Balance_Score}"
    )

    # Si le scaler est absent le modèle blessure ne peut pas fonctionner
    # On retourne NON_DISPONIBLE → Java active le fallback heuristique
    if INJURY_SCALER_MISSING:
        logger.warning("⚠️ Scaler absent — prédiction blessure désactivée")
        return {
            "injury_risk":    0,
            "label":          "non disponible",
            "risk_level":     "NON_DISPONIBLE",
            "riskLevel":      "NON_DISPONIBLE",
            "confidence":     0.0,
            "proba_injured":  0.0,
            "injuryRisk":     0.0,
            "source":         "MODEL_UNAVAILABLE",
            "scaler_missing": True,
            "warning":        "Scaler absent. Relancez train.py. Le fallback Java est utilisé.",
        }

    try:
        # Construction du tableau de features dans l'ordre exact de INJURY_FEATURES
        features = pd.DataFrame([{
            "Age":                     data.Age,
            "Training_Intensity":      data.Training_Intensity,
            "Training_Hours_Per_Week": data.Training_Hours_Per_Week,
            "Recovery_Days_Per_Week":  data.Recovery_Days_Per_Week,
            "Fatigue_Score":           data.Fatigue_Score,
            "Load_Balance_Score":      data.Load_Balance_Score,
            "WeightLiftedNorm":        data.WeightLiftedNorm,
            "HasCardio":               data.HasCardio,
            "CardioDuration":          data.CardioDuration,
            "CardioIntensity":         data.CardioIntensity,
            "MuscleRiskScore":         data.MuscleRiskScore,
            "SessionsPerWeek":         data.SessionsPerWeek,
            "Gender":                  data.Gender,
            "BMI":                     data.BMI,
        }])

        features = features[INJURY_FEATURES]

        # Application de la normalisation : même transformation qu'à l'entraînement
        # Obligatoire car le modèle blessure a appris sur des données normalisées
        features_scaled = pd.DataFrame(
            injury_scaler.transform(features), columns=features.columns
        )

        # Prédiction ML sur les features normalisées
        prediction      = injury_model.predict(features_scaled)
        proba           = injury_model.predict_proba(features_scaled)
        base_confidence = float(proba.max())
        base_risk_score = float(proba[0][1]) if proba.shape[1] > 1 else base_confidence

        # Application des multiplicateurs (pas de pain_multiplier pour blessure)
        level_multi  = get_injury_level_multiplier(data.fitnessLevel)
        sleep_multi  = get_sleep_multiplier(data.avgSleepHours)
        stress_multi = get_stress_multiplier(data.stressLevel)
        rest_multi   = get_rest_multiplier(data.avgRestSeconds or 90.0)

        adjusted_score = base_risk_score * level_multi * sleep_multi * stress_multi * rest_multi
        adjusted_score = min(1.0, max(0.0, adjusted_score))

        # Décision sur 3 niveaux selon le score ajusté
        # > 0.7 → élevé  / > 0.4 → modéré  / sinon → faible
        if adjusted_score > 0.7:
            risk_level  = "ÉLEVÉ"
            label       = "risque élevé"
            injury_risk = 1
        elif adjusted_score > 0.4:
            risk_level  = "MODÉRÉ"
            label       = "risque modéré"
            injury_risk = 0
        else:
            risk_level  = "FAIBLE"
            label       = "risque faible"
            injury_risk = 0

        # Retour du résultat à Java
        # risk_level ET riskLevel : double clé pour compatibilité snake_case/camelCase
        # proba_injured ET injuryRisk : double clé pour Java et Flutter
        return {
            "injury_risk":   injury_risk,
            "label":         label,
            "risk_level":    risk_level,
            "riskLevel":     risk_level,
            "confidence":    round(base_confidence, 2),
            "proba_injured": round(adjusted_score, 2),
            "injuryRisk":    round(adjusted_score, 2),
            "source":        "MODEL",
            "multipliers_applied": {
                "level":       level_multi,
                "sleep":       sleep_multi,
                "stress":      stress_multi,
                "rest":        rest_multi,
                "final_score": round(adjusted_score, 3),
            },
        }

    except Exception as e:
        logger.error(f"❌ Erreur injury: {str(e)}")
        raise HTTPException(status_code=500, detail=f"Injury prediction error: {str(e)}")


# POST /retrain — déclencher le réentraînement avec les feedbacks des coachs
# Java envoie les données de feedback accumulées (minimum 10 requis)
# Le réentraînement se lance en arrière-plan pour ne pas bloquer le serveur
@app.post("/retrain")
def retrain(data: RetrainData, background_tasks: BackgroundTasks):
    logger.info(f"🔁 Réentraînement demandé — {data.totalSamples} samples")

    # Vérification du minimum requis avant de lancer quoi que ce soit
    if not data.readyToRetrain:
        return {
            "success": False,
            "message": f"Données insuffisantes : {data.totalSamples}/{data.minimumRequired} requis.",
        }

    # Détection des champs texte dans les feedbacks (le ML n'accepte que des nombres)
    text_fields_detected = []
    for sample in data.data:
        for key, val in sample.items():
            if isinstance(val, str) and key not in ("fatigue_label", "injury_label"):
                text_fields_detected.append(key)
    if text_fields_detected:
        unique_text = list(set(text_fields_detected))
        logger.warning(f"⚠️ Champs texte détectés (ignorés par le ML): {unique_text}")

    try:
        # Sauvegarde des feedbacks dans un fichier JSON horodaté
        # train.py lira ce fichier lors du réentraînement
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        filename  = RETRAIN_DATA_DIR / f"retrain_data_{timestamp}.json"

        with open(filename, "w", encoding="utf-8") as f:
            json.dump({
                "timestamp":    timestamp,
                "totalSamples": data.totalSamples,
                "data":         data.data,
            }, f, indent=2, ensure_ascii=False)

        # Lancement du réentraînement en arrière-plan (thread séparé)
        # Le serveur répond immédiatement sans attendre la fin du réentraînement
        background_tasks.add_task(_retrain_models)

        return {
            "success":         True,
            "modelVersion":    f"v4.1.{timestamp}",
            "samplesReceived": data.totalSamples,
            "savedFile":       str(filename),
            "fatigueAccuracy": "N/A (calcul après réentraînement)",
            "injuryAccuracy":  "N/A (calcul après réentraînement)",
            "message":         f"Réentraînement déclenché — {data.totalSamples} feedbacks en cours de traitement.",
        }

    except Exception as e:
        logger.error(f"❌ Erreur retrain: {str(e)}")
        raise HTTPException(status_code=500, detail=f"Retrain error: {str(e)}")


# GET /stats — informations générales sur l'état du serveur
# Retourne les modèles chargés, les features, les multiplicateurs actifs
@app.get("/stats")
def get_stats():
    retrain_files = list(RETRAIN_DATA_DIR.glob("retrain_data_*.json"))
    return {
        "version":            "4.1",
        "models_loaded":      {"fatigue": fatigue_model is not None, "injury": injury_model is not None},
        "scaler_available":   not INJURY_SCALER_MISSING,
        "retrain_data_files": len(retrain_files),
        "features": {
            "fatigue_ml":             FATIGUE_FEATURES,
            "injury_ml":              INJURY_FEATURES,
            "post_model_adjustments": ["fitnessLevel", "avgSleepHours", "stressLevel", "painLevel (fatigue)"],
        },
        "multipliers": {
            "fatigue_level": FATIGUE_LEVEL_MULTIPLIER,
            "injury_level":  INJURY_LEVEL_MULTIPLIER,
            "sleep":         SLEEP_MULTIPLIER,
            "stress":        STRESS_MULTIPLIER,
            "rest":          REST_MULTIPLIER,
        },
        "uptime": datetime.now().isoformat(),
    }


# Point d'entrée : démarre le serveur uvicorn sur le port 5001
# reload=True : redémarre automatiquement si le code change (développement uniquement)
if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=5001, reload=True)