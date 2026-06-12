# train.py — Script d'entraînement des modèles ML pour Smart Gym
# Rôle : lire les datasets CSV, entraîner les modèles fatigue et blessure,
#         sauvegarder les fichiers .pkl utilisés par app.py
# Lancement standard : python train.py
# Réentraînement     : python train.py --retrain --use-feedback

# ─────────────────────────────────────────────
# IMPORTATION DES BIBLIOTHÈQUES
# pandas              : lecture des CSV et manipulation des tableaux de données
# numpy               : calculs numériques (seuils, clip, select)
# train_test_split    : sépare les données en 80% entraînement / 20% test
# SMOTE               : rééquilibre les classes minoritaires (génère des exemples synthétiques)
# GradientBoosting    : algorithme ML retenu — arbres de décision en séquence
# accuracy_score      : mesure le % de prédictions correctes sur le jeu de test
# classification_report : affiche précision, rappel et F1 par classe
# LabelEncoder        : convertit le genre texte (Male/Female) en 0/1
# StandardScaler      : normalise les features blessure (même échelle pour toutes)
# SimpleImputer       : remplace les valeurs manquantes par la médiane
# joblib              : sauvegarde et charge les modèles .pkl
# argparse            : lit les arguments --retrain et --use-feedback en ligne de commande
# ─────────────────────────────────────────────
import pandas as pd
import numpy as np
from sklearn.model_selection import train_test_split
from imblearn.over_sampling import SMOTE
from sklearn.ensemble import GradientBoostingClassifier
from sklearn.metrics import accuracy_score, classification_report
from sklearn.preprocessing import LabelEncoder, StandardScaler
from sklearn.impute import SimpleImputer
import joblib
import os
import json
import argparse
from pathlib import Path

# Création du dossier model/ s'il n'existe pas encore
# C'est ici que seront sauvegardés les fichiers .pkl lus par app.py
os.makedirs("model", exist_ok=True)

# LabelEncoder : convertit les valeurs texte en nombres (ex: "Male" → 1, "Female" → 0)
le = LabelEncoder()

# StandardScaler : normalise les features blessure (moyenne=0, écart-type=1)
# Obligatoire pour le modèle blessure car les features ont des échelles très différentes
scaler = StandardScaler()

# SimpleImputer : remplace les NaN par la médiane de chaque colonne
imputer = SimpleImputer(strategy='median')

# ─────────────────────────────────────────────
# ARGUMENTS EN LIGNE DE COMMANDE
# --retrain       : active le mode réentraînement (fusionne les feedbacks coach)
# --use-feedback  : lit les fichiers JSON dans retrain_data/ et les ajoute au dataset
# Exemple : python train.py --retrain --use-feedback
# ─────────────────────────────────────────────
parser = argparse.ArgumentParser()
parser.add_argument("--retrain",      action="store_true", help="Mode réentraînement")
parser.add_argument("--use-feedback", action="store_true", help="Utiliser les feedbacks")
args = parser.parse_args()


# ══════════════════════════════════════════════════════════════
# MODÈLE 1 — FATIGUE
# Dataset : data/exercise_dataset.csv (3 864 lignes)
# Label   : dérivé du 75e percentile de fréquence cardiaque
#           FC > seuil → fatigué (1)  /  sinon → normal (0)
# Sortie  : model/fatigue_model.pkl + model/fatigue_features.pkl
# ══════════════════════════════════════════════════════════════

print("📊 Chargement des données fatigue...")

# Lecture du CSV et encodage du genre en numérique
df_fatigue = pd.read_csv("data/exercise_dataset.csv")
df_fatigue["Gender"] = le.fit_transform(df_fatigue["Gender"])

# Suppression des lignes avec des valeurs manquantes sur les colonnes essentielles
df_fatigue = df_fatigue.dropna(subset=["Heart Rate", "Exercise Intensity", "Duration", "BMI", "Age"])

# Création du label fatigue :
# une séance est "fatiguée" si sa FC est dans le top 25% du dataset (75e percentile)
df_fatigue["fatigue"] = (df_fatigue["Heart Rate"] > df_fatigue["Heart Rate"].quantile(0.75)).astype(int)

print("=== FATIGUE — distribution labels ===")
print(df_fatigue["fatigue"].value_counts())

# ── Construction des features dérivées ──
# Ces colonnes n'existent pas dans le CSV brut : on les calcule pour aligner
# le dataset d'entraînement avec ce que Java envoie à app.py à l'inférence

# WeightLifted : priorité Actual Weight, sinon Calories Burn / 10 (proxy)
if "Actual Weight" in df_fatigue.columns:
    df_fatigue["WeightLifted"] = df_fatigue["Actual Weight"]
else:
    cal_col = "Calories Burn" if "Calories Burn" in df_fatigue.columns else "Calories_Burned"
    df_fatigue["WeightLifted"] = df_fatigue.get(cal_col, pd.Series([50] * len(df_fatigue))) / 10

# Intensity : copie directe de Exercise Intensity
df_fatigue["Intensity"] = df_fatigue["Exercise Intensity"]

# HasCardio : 1 si intensité >= 6 (proxy cardio dans le dataset)
df_fatigue["HasCardio"] = (df_fatigue["Exercise Intensity"] >= 6).astype(int)

# CardioDurationMinutes : estimation à partir de la durée totale si cardio présent
df_fatigue["CardioDurationMinutes"] = df_fatigue["Duration"] * df_fatigue["HasCardio"] * 0.3

# CardioIntensity : intensité du cardio (0 si pas de cardio)
df_fatigue["CardioIntensity"] = df_fatigue["Exercise Intensity"] * df_fatigue["HasCardio"]

# MuscleRiskScore : score de risque musculaire selon la charge soulevée
# Mêmes seuils que TrainingSession.getExerciseBasedMuscleRiskScore() côté Java
def muscle_risk_from_weight(avg_weight: np.ndarray) -> np.ndarray:
    return np.select(
        [avg_weight < 20, avg_weight < 40, avg_weight < 60, avg_weight < 100],
        [1.0, 1.5, 2.0, 2.5],
        default=3.0,
    )

df_fatigue["MuscleRiskScore"] = muscle_risk_from_weight(df_fatigue["WeightLifted"].values)

# RecoveryDaysPerWeek : proxy car le CSV n'a pas de dates de séances
# En production Java : 7 − nombre de jours distincts avec séance sur les 7 derniers jours
estimated_training_days = np.clip(
    np.round(df_fatigue["Intensity"] * 0.35 + df_fatigue["Duration"] / 25.0),
    1, 6,
)
df_fatigue["RecoveryDaysPerWeek"] = np.clip(7 - estimated_training_days, 1, 6).astype(int)

# TotalDuration : durée musculation + durée cardio
# Doit être identique à ce que app.py calcule à l'inférence
df_fatigue["TotalDuration"] = df_fatigue["Duration"] + df_fatigue["CardioDurationMinutes"]

# ── Liste des 12 features fatigue ──
# Ordre EXACT à respecter — doit correspondre à FATIGUE_FEATURES dans app.py
# Ne pas modifier sans synchroniser app.py en même temps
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

# X = features (entrées du modèle)  |  y = label (ce qu'on veut prédire)
X_fatigue = df_fatigue[FATIGUE_FEATURES]
y_fatigue = df_fatigue["fatigue"]

# SMOTE : génère des exemples synthétiques de la classe minoritaire
# Évite que le modèle apprenne à toujours prédire "normal"
smote = SMOTE(random_state=42, sampling_strategy=1.0)
X_fat_res, y_fat_res = smote.fit_resample(X_fatigue, y_fatigue)

# Split 80/20 : 80% pour apprendre, 20% pour évaluer (jamais vu à l'entraînement)
X_train, X_test, y_train, y_test = train_test_split(
    X_fat_res, y_fat_res, test_size=0.2, random_state=42)

# Gradient Boosting : 200 arbres, profondeur max 4, learning rate 0.05
# Chaque arbre corrige les erreurs du précédent
fatigue_model = GradientBoostingClassifier(
    n_estimators=200, max_depth=4, learning_rate=0.05,
    min_samples_leaf=3, random_state=42
)
fatigue_model.fit(X_train, y_train)
y_pred = fatigue_model.predict(X_test)

# Affichage des métriques sur le jeu de test (hors-échantillon)
print("\n=== FATIGUE — résultats ===")
print("Accuracy:", round(accuracy_score(y_test, y_pred), 4))
print(classification_report(y_test, y_pred, zero_division=0))

# Sauvegarde du modèle et de la liste des features pour app.py
joblib.dump(fatigue_model,    "model/fatigue_model.pkl")
joblib.dump(FATIGUE_FEATURES, "model/fatigue_features.pkl")
print("✅ Modèle fatigue sauvegardé\n")


# ══════════════════════════════════════════════════════════════
# MODÈLE 2 — BLESSURE
# Dataset : multimodal_sports_injury_dataset.csv (15 420 lignes)
# Label   : injury_occurred → binaire (0 = pas de blessure, 1 = blessure)
# Sortie  : model/injury_model.pkl + model/injury_features.pkl + model/injury_scaler.pkl
# ══════════════════════════════════════════════════════════════

print("📊 Chargement du dataset Multimodal Sports Injury...")
df_injury = pd.read_csv("multimodal_sports_injury_dataset.csv")
print(f"✅ {len(df_injury)} lignes chargées")

# Suppression des lignes sans label (impossible d'entraîner sans cible)
df_injury = df_injury.dropna(subset=['injury_occurred'])
print(f"✅ Après suppression des NaN dans target: {len(df_injury)} lignes")

# Encodage du genre en numérique
df_injury['gender_encoded'] = le.fit_transform(df_injury['gender'])
unique_values = df_injury['injury_occurred'].unique()
print(f"Valeurs uniques de injury_occurred: {unique_values}")

# Conversion en label binaire :
# si 3 classes (0, 1, 2) → tout > 0 devient 1 (blessure)
# si 2 classes déjà → on garde tel quel
if len(unique_values) == 3:
    df_injury['injury_binary'] = (df_injury['injury_occurred'] > 0).astype(int)
else:
    df_injury['injury_binary'] = df_injury['injury_occurred']

print(f"Distribution target:\n{df_injury['injury_binary'].value_counts()}")

# ── Construction du tableau de features blessure ──
# Chaque colonne du CSV est mappée vers une feature du modèle
df_clean = pd.DataFrame()
df_clean['Age']                     = df_injury['age'].values
df_clean['Gender']                  = df_injury['gender_encoded'].values
df_clean['BMI']                     = df_injury['bmi'].values
df_clean['Training_Intensity']      = df_injury['training_intensity'].fillna(5).values
df_clean['Training_Hours_Per_Week'] = (df_injury['training_duration'].fillna(60) / 60).values
df_clean['Fatigue_Score']           = df_injury['fatigue_index'].fillna(5).values
df_clean['Recovery_Days_Per_Week']  = (df_injury['recovery_score'].fillna(5) / 10).values

# Load_Balance_Score : ratio charge d'entraînement / récupération
df_clean['Load_Balance_Score'] = (
    df_injury['training_load'].fillna(5) /
    df_injury['recovery_score'].fillna(5).clip(lower=1)
).clip(0, 10).values

# Features cardio et charge : estimées car absentes du CSV blessure
# En production, ces valeurs viennent des séances réelles enregistrées par le membre
df_clean['HasCardio']        = np.random.choice([0, 1], size=len(df_injury), p=[0.4, 0.6])
df_clean['CardioDuration']   = np.random.uniform(0, 60, len(df_injury)) * df_clean['HasCardio']
df_clean['CardioIntensity']  = np.random.uniform(0, 10, len(df_injury)) * df_clean['HasCardio']
df_clean['WeightLiftedNorm'] = np.random.uniform(20, 150, len(df_injury))

# MuscleRiskScore : dérivé de l'activité musculaire et des angles articulaires
df_clean['MuscleRiskScore'] = (
    (df_injury['muscle_activity'].fillna(50) / 100) * 2 +
    (df_injury['joint_angles'].fillna(0) / 50)
).clip(1, 3).values

# SessionsPerWeek : estimation à partir de la durée d'entraînement hebdomadaire
df_clean['SessionsPerWeek'] = (
    df_injury['training_duration'].fillna(60) / 60 / 1.5
).clip(1, 7).round().values

# Réinitialisation des index pour garantir l'alignement X / y
df_clean = df_clean.reset_index(drop=True)
y_base   = df_injury['injury_binary'].reset_index(drop=True)


# ══════════════════════════════════════════════════════════════
# INTÉGRATION DES FEEDBACKS COACH (mode réentraînement)
# Activé uniquement avec : python train.py --retrain --use-feedback
# Lit les fichiers JSON dans retrain_data/ et les fusionne au dataset
# Permet au modèle de s'améliorer avec les corrections terrain des coachs
# ══════════════════════════════════════════════════════════════

if args.retrain and args.use_feedback:
    feedback_files = list(Path("retrain_data").glob("retrain_data_*.json"))
    all_feedback   = []

    # Lecture de tous les fichiers de feedback disponibles
    for f in feedback_files:
        try:
            with open(f, "r", encoding="utf-8") as file:
                data          = json.load(file)
                feedback_data = data.get("data", [])
                if feedback_data:
                    all_feedback.extend(feedback_data)
                    print(f"📊 {len(feedback_data)} feedbacks chargés depuis {f.name}")
        except Exception as e:
            print(f"⚠️ Erreur lecture {f.name}: {e}")

    if all_feedback:
        print(f"📊 Total: {len(all_feedback)} feedbacks")
        df_feedback = pd.DataFrame(all_feedback)

        # Colonnes obligatoires avec valeurs par défaut si absentes du feedback
        required_cols = {
            "injury_binary": 0,
            "fatigue_binary": 0,
            "coach_rating": 3,
            "duration": 60,
            "intensity": 5,
            "weightLifted": 50,
            "age": 30,
            "gender": 1,
            "bmi": 22.5,
            "hasCardio": 0,
            "painLevel": 0,
            "totalDuration": 60,
        }
        for col, default in required_cols.items():
            if col not in df_feedback.columns:
                print(f"⚠️ Colonne {col} manquante — valeur par défaut: {default}")
                df_feedback[col] = default

        # Extraction du label blessure AVANT toute transformation du DataFrame
        y_feedback = df_feedback['injury_binary'].fillna(0).astype(int).reset_index(drop=True)

        # Mapping des colonnes feedback → colonnes du modèle blessure
        df_fb_mapped = pd.DataFrame()
        df_fb_mapped['Age']                     = df_feedback.get('age',          30)
        df_fb_mapped['Gender']                  = df_feedback.get('gender',        1)
        df_fb_mapped['BMI']                     = df_feedback.get('bmi',          22.5)
        df_fb_mapped['Training_Intensity']      = df_feedback.get('intensity',     5)
        df_fb_mapped['Training_Hours_Per_Week'] = df_feedback.get('duration',     60) / 60
        df_fb_mapped['Fatigue_Score']           = df_feedback.get('painLevel',     0)
        df_fb_mapped['Recovery_Days_Per_Week']  = 2
        df_fb_mapped['Load_Balance_Score']      = 1.0
        df_fb_mapped['HasCardio']               = df_feedback.get('hasCardio',     0)
        df_fb_mapped['CardioDuration']          = 0.0
        df_fb_mapped['CardioIntensity']         = 0.0
        df_fb_mapped['WeightLiftedNorm']        = df_feedback.get('weightLifted', 50)
        df_fb_mapped['MuscleRiskScore']         = 1.0
        df_fb_mapped['SessionsPerWeek']         = 3.0
        df_fb_mapped = df_fb_mapped.reset_index(drop=True)

        # Fusion dataset de base + feedbacks (X et y concaténés séparément)
        df_clean = pd.concat([df_clean, df_fb_mapped], ignore_index=True)
        y_base   = pd.concat([y_base, y_feedback],     ignore_index=True)

        print(f"✅ Après ajout feedbacks: X={len(df_clean)} lignes, y={len(y_base)} lignes")
    else:
        print("📊 Aucun feedback trouvé, entraînement standard")


# ── Nettoyage final : suppression des lignes avec NaN ──
# X et y sont filtrés simultanément pour garder l'alignement
print(f"Avant suppression des NaN: {len(df_clean)} lignes")
mask     = df_clean.notna().all(axis=1) & y_base.notna()
df_clean = df_clean[mask].reset_index(drop=True)
y        = y_base[mask].reset_index(drop=True)
print(f"Après suppression des NaN: {len(df_clean)} lignes — y={len(y)}")

# Vérification de sécurité : X et y doivent avoir exactement le même nombre de lignes
assert len(df_clean) == len(y), \
    f"ERREUR : X ({len(df_clean)}) et y ({len(y)}) ont des tailles différentes !"

# ── Liste des 14 features blessure ──
# Ordre EXACT à respecter — doit correspondre à INJURY_FEATURES dans app.py
INJURY_FEATURES = [
    "Age", "Training_Intensity", "Training_Hours_Per_Week",
    "Recovery_Days_Per_Week", "Fatigue_Score", "Load_Balance_Score",
    "WeightLiftedNorm", "HasCardio", "CardioDuration",
    "CardioIntensity", "MuscleRiskScore", "SessionsPerWeek",
    "Gender", "BMI",
]

X = df_clean[INJURY_FEATURES]

print(f"NaN dans X: {X.isna().sum().sum()}")
print(f"NaN dans y: {y.isna().sum()}")
print(f"✅ {len(X)} lignes préparées — y distribution: {y.value_counts().to_dict()}")

# Normalisation des features blessure (moyenne=0, écart-type=1)
# Le scaler est sauvegardé pour que app.py applique la même transformation à l'inférence
X_scaled = scaler.fit_transform(X)
X_scaled = pd.DataFrame(X_scaled, columns=X.columns)

# SMOTE : rééquilibrage des classes blessure (minorité = cas de blessure)
smote = SMOTE(random_state=42, sampling_strategy=1.0)
X_resampled, y_resampled = smote.fit_resample(X_scaled, y)

print(f"📊 Après SMOTE: {pd.Series(y_resampled).value_counts().to_dict()}")

# Split 80/20 sur les données rééquilibrées et normalisées
X_train, X_test, y_train, y_test = train_test_split(
    X_resampled, y_resampled, test_size=0.2, random_state=42)

# Entraînement du modèle blessure (mêmes hyperparamètres que fatigue)
injury_model = GradientBoostingClassifier(
    n_estimators=200, max_depth=4, learning_rate=0.05,
    min_samples_leaf=3, random_state=42
)
injury_model.fit(X_train, y_train)
y_pred = injury_model.predict(X_test)

# Affichage des métriques et importances des features
print("\n=== BLESSURE — résultats ===")
print("Accuracy:", round(accuracy_score(y_test, y_pred), 4))
print(classification_report(y_test, y_pred, zero_division=0))

print("\nFeature importances:")
for name, imp in zip(INJURY_FEATURES, injury_model.feature_importances_):
    print(f"  {name}: {imp:.4f}")

# Sauvegarde du modèle, des features et du scaler pour app.py
joblib.dump(injury_model,    "model/injury_model.pkl")
joblib.dump(INJURY_FEATURES, "model/injury_features.pkl")
joblib.dump(scaler,           "model/injury_scaler.pkl")

print("\n✅ Tous les modèles sauvegardés avec succès !")
print(f"   - Fatigue  : {len(df_fatigue)} lignes base + FATIGUE_FEATURES={len(FATIGUE_FEATURES)} features")
print(f"   - Blessure : {len(df_clean)} lignes totales après concat + nettoyage")
