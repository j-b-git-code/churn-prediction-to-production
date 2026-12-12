# Churn Prediction to Production

**Which subscribers are about to leave, and is it worth fighting for them?**

A subscription business wanted to know which customers of its *Healthy Meals* product were likely to churn at renewal, and where to put its retention budget. I built the model end to end: feature engineering in SQL on Snowflake, model selection in Python, scoring of a new customer cohort, a revenue-weighted view of risk, and a live web app that anyone on the business side can use without touching code.

> Capstone work from my M.S. in Data, Analytics and Insights at UW-Madison. The company ("Optima Life") and its data are a realistic simulated dataset provided for the course.

## The answer for the business

| | |
|---|---|
| **Model** | Gradient boosted trees, **0.88 AUC** on a held-out test set |
| **Who's at risk** | The riskiest quarter of customers has a **23%** predicted churn probability, versus **0.4%** for the safest quarter |
| **Is risk tied to value?** | No. Average ARR per customer is about **$93 in every risk tier**, and lifetime value is flat (about $1,110 to $1,120) |
| **Recommendation** | Spend retention effort on the highest-risk quartile. There's no revenue tradeoff to manage, because every tier is worth about the same per customer, so the money should go where the churn actually is |

![Churn probability vs. customer lifetime revenue by risk quartile](images/churn_probability_vs_cltr_by_quartile.png)

## How it was built

**1. Features in SQL (Snowflake).** The cohort is every customer with an active Healthy Meals subscription on Jan 1, 2023 whose term ends in 2023, so each one hits a real renew-or-leave decision. Prior-year activity is rolled up with CTEs into sessions, session minutes, active days and active quarters, then joined to demographics. 130,543 customers, 11.2% churn. See [`sql/feature_sql.sql`](sql/feature_sql.sql).

**2. Model selection.** Three candidates, 5-fold stratified cross-validation, scored on AUC:

| Model | CV AUC |
|---|---|
| Logistic regression (baseline) | 0.858 |
| Random forest | 0.874 |
| **Histogram gradient boosting** | **0.876** (after tuning and two engineered features) |

The tree models beat the linear baseline by almost two points, a sign of real non-linear structure in how engagement relates to churn. I added two engagement-quality ratios (average session length, sessions per active day) to test whether *how* people use the product mattered beyond *how much*. They helped, but only a little, which pointed to interactions between activity and demographics as the bigger signal. Final test-set AUC: **0.8797**.

![ROC curve on the held-out test set](images/roc_curve_test_set.png)

**3. Scoring a new cohort.** The saved pipeline scores customers active on Jan 1, 2025, using 2024 activity, and splits them into four equal-size risk quartiles. See [`sql/scoring_sql.sql`](sql/scoring_sql.sql).

**4. Putting a dollar value on risk.** Gross retention and customer lifetime revenue (CLTR) per quartile come from point-in-time ARR snapshots (Dec 2023 to Dec 2024), with retained ARR capped at the starting ARR so expansion doesn't inflate a *gross* retention number. See [`sql/grr_sql.sql`](sql/grr_sql.sql).

**5. Deployment.** I prototyped in Colab first to confirm the pickled pipeline loads and scores correctly, then deployed a Streamlit app on Streamlit Community Cloud. A user enters a customer profile and gets a churn probability back. The app reads the categorical options straight from the fitted encoder, so the dropdowns can never drift out of sync with training.

## What I'd tell the exec sponsor

- The model is good enough to act on. At 0.88 AUC it separates likely churners from loyal customers far better than gut feel or a single usage threshold.
- Don't build a "save the big accounts" program for this product. Value per customer doesn't vary by risk, so a simple rule wins: work the top risk quartile first.
- The near-100% gross retention in the scored cohort is survivorship, not health. Everyone in it had already renewed once. Judge the program on next year's renewals, not this number.
- Next steps would be adding product-usage events beyond session counts, retraining on a schedule, and A/B testing the retention offer on the top quartile so the spend is measured, not assumed.

## Repo contents

```
notebooks/
  01_churn_model_training_and_cltr_analysis.ipynb   # SQL pull, EDA, features, model selection, scoring, CLTR
  02_deployment_prototype.ipynb                     # Colab prototype that validates the saved pipeline
app/
  churn_app.py          # Streamlit app
  churn_model.pkl       # Trained scikit-learn pipeline
  requirements.txt, runtime.txt
sql/                    # Feature, scoring and retention queries pulled out of the notebook
images/                 # Charts used above
```

## Run it

```bash
cd app
pip install -r requirements.txt
streamlit run churn_app.py
```

The notebooks query a course Snowflake account that won't be available to you. They're here to show the full workflow, and the outputs are saved in place. The Snowflake connection prompts for a token at runtime, and no credentials are stored in this repo.

**Stack:** Snowflake SQL, Python, pandas, scikit-learn, joblib, matplotlib, Streamlit
