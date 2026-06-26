import random
import re
from datetime import datetime, timedelta

# Base de connaissances CIM-10 et prescriptions
CIM10_KNOWLEDGE = {
    "I10": {
        "libelle": "Hypertension essentielle",
        "suggestions": [
            "IEC (Enalapril 5mg matin)",
            "ARA II (Losartan 50mg)",
            "Diurétiques (Hydrochlorothiazide 25mg)",
        ],
    },
    "E11": {
        "libelle": "Diabète non insulino-dépendant",
        "suggestions": [
            "Metformine 500mg x2/jour",
            "Sulfamides (Glibenclamide 5mg)",
            "Surveillance glycémie",
        ],
    },
    "J45": {
        "libelle": "Asthme",
        "suggestions": [
            "Salbutamol spray 100µg x2/jour",
            "Corticostéroïdes inhalés (Béclométasone)",
            "Éviter les allergènes",
        ],
    },
    "N18": {
        "libelle": "Insuffisance rénale chronique",
        "suggestions": [
            "IEC (Ramipril 2.5mg)",
            "Diurétiques de l'anse",
            "Restriction protéique",
        ],
    },
    "I50": {
        "libelle": "Insuffisance cardiaque",
        "suggestions": [
            "Diurétiques (Furosémide 40mg)",
            "Bêta-bloquants (Bisoprolol)",
            "IEC (Périndopril)",
        ],
    },
    "J44": {
        "libelle": "BPCO",
        "suggestions": [
            "Bronchodilatateurs (Salbutamol)",
            "Corticostéroïdes inhalés",
            "Arrêt du tabac",
            "Vaccination grippale",
        ],
    },
    "K29": {
        "libelle": "Gastrite",
        "suggestions": ["IPP (Oméprazole 20mg)", "Antiacides", "Régime alimentaire"],
    },
    "M54": {
        "libelle": "Lombalgie",
        "suggestions": [
            "Paracétamol 1g x3/jour",
            "Anti-inflammatoires (Ibuprofène)",
            "Kinésithérapie",
        ],
    },
    "B34": {
        "libelle": "Infection virale",
        "suggestions": ["Paracétamol si fièvre", "Repos", "Hydratation"],
    },
    "R51": {
        "libelle": "Céphalées",
        "suggestions": ["Paracétamol 1g", "Ibuprofène 400mg", "Hydratation", "Repos"],
    },
}


def suggerer_prescription(diagnostic):
    """Suggère une prescription basée sur le diagnostic"""
    diagnostic_lower = diagnostic.lower()

    # Recherche par code ou libellé
    for code, data in CIM10_KNOWLEDGE.items():
        if code in diagnostic or data["libelle"].lower() in diagnostic_lower:
            suggestions = data["suggestions"]
            return f"Prescription suggérée pour {data['libelle']}:\n- " + "\n- ".join(
                suggestions
            )

    # Suggestion générique
    return "Aucune suggestion automatique pour ce diagnostic.\nPrescription : Traitement symptomatique selon évaluation clinique."


def prioriser_rendez_vous(rdvs):
    """Priorise les rendez-vous par urgence médicale (IA simplifiée)"""
    mots_urgence = [
        "urgence",
        "douleur",
        "fièvre",
        "infection",
        "détresse",
        "critique",
        "aigu",
    ]
    mots_modere = ["suivi", "contrôle", "routine", "chronique", "renouvellement"]

    for rdv in rdvs:
        score = 0
        motif = (rdv.get("motif", "") + " " + rdv.get("notes", "")).lower()

        # Calcul du score d'urgence
        for mot in mots_urgence:
            if mot in motif:
                score += 10
        for mot in mots_modere:
            if mot in motif:
                score += 3

        # Patients âgés > 70 ans
        age = rdv.get("age", 0)
        if age > 70:
            score += 5
        elif age > 80:
            score += 8

        rdv["priorite"] = score
        if score >= 10:
            rdv["raison_priorite"] = "Urgence médicale"
        elif score >= 5:
            rdv["raison_priorite"] = "À traiter rapidement"
        else:
            rdv["raison_priorite"] = "Routine"

    return sorted(rdvs, key=lambda x: x["priorite"], reverse=True)


def calculer_age(date_naissance):
    """Calcule l'âge à partir de la date de naissance"""
    if not date_naissance:
        return 0
    today = datetime.now().date()
    return (
        today.year
        - date_naissance.year
        - ((today.month, today.day) < (date_naissance.month, date_naissance.day))
    )
