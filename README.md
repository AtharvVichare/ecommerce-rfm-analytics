# E-commerce Customer Analytics — RFM & K-Means Segmentation

An end-to-end customer analytics project built on the **UCI Online Retail II** dataset (`2009–2011`, **1,067,371** raw rows → **779,425** cleaned transactions, **5,878** customers, **£17.37M** gross revenue).

## Key Findings
- **UK Concentration:** £14.39M (**82.82%**) domestic vs. £2.99M (**17.18%**) across 40 international markets.
- **Seasonality:** Strong Q4 holiday surge (peak full month `2010-11`: **£1.17M**); orders peak **Thursday midday** (21.6% of revenue).
- **Pareto Concentration:** **992 SKUs (21.4%)** drive **80%** of sales; **72.4%** repeat customers contribute **96.8%** (£16.81M) of revenue.
- **RFM & K-Means (`k=4`, Silhouette `0.3664`):**
  - **Champions / High-Value:** 1,204 customers (**20.5%**) → **£12.86M (74.0%)**
  - **Loyal / Core Repeat:** 1,455 customers (**24.8%**) → **£2.83M (16.3%)**, avg 231 days inactive *(primary win-back target)*
  - **Recent / Occasional:** 1,261 customers (**21.5%**) → **£1.07M (6.2%)**
  - **Hibernating / At Risk:** 1,958 customers (**33.3%**) → **£0.62M (3.6%)**

## Project Structure
```text
├── 01_data_cleaning.ipynb               # 10-stage Pandas/NumPy cleaning pipeline
├── 02_exploratory_data_analysis.ipynb   # 5-section business EDA + summary exports
├── 03_rfm_and_kmeans_segmentation.ipynb # Rule-based RFM + log-scaled K-Means
├── app.py                               # Live interactive Streamlit + Plotly dashboard
├── generate_rfm_plotly.py               # Standalone interactive HTML chart generator
├── powerbi_dashboard_guide.md           # Star schema, DAX measures & 3-page layout
├── mysql/                               # Normalized MySQL 8.0 schema, import & 12 queries
├── eda_outputs/                         # Compact EDA summary CSVs
├── rfm_outputs/                         # RFM/K-Means CSVs & standalone Plotly HTMLs
└── Power Bi/                            # Ecommerce.pbix & exported Ecommerce.pdf
```

## Run the Interactive Dashboard Locally
```bash
pip install -r requirements.txt
streamlit run app.py
```

## Deploy for Free (Streamlit Community Cloud)
1. Push this repository to GitHub (the `.gitignore` automatically skips the large raw Excel & cleaned CSV files).
2. Visit [share.streamlit.io](https://share.streamlit.io) → sign in with GitHub → **New app**.
3. Select this repo, branch `main`, main file path `app.py` → **Deploy**.
