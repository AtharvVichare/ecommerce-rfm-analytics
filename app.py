"""
Interactive E-commerce Customer Analytics Dashboard (Streamlit + Plotly)
Uses the compact summary CSVs in eda_outputs/ and rfm_outputs/ so it loads
in <1 second and deploys cleanly to Streamlit Community Cloud (zero huge files).
"""
from pathlib import Path
import numpy as np
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
from plotly.subplots import make_subplots
import streamlit as st

# ---------------------------------------------------------------------------
# Page Configuration & Styling
# ---------------------------------------------------------------------------
st.set_page_config(
    page_title="E-commerce Customer Analytics | RFM & K-Means",
    page_icon="📊",
    layout="wide",
    initial_sidebar_state="expanded",
)

st.markdown(
    """
    <style>
        .block-container { padding-top: 1.5rem; padding-bottom: 2rem; }
        div[data-testid="stMetric"] {
            background-color: #ffffff;
            border: 1px solid #cbd5e1;
            border-left: 4px solid #2b6cb0;
            border-radius: 10px;
            padding: 14px 16px;
            box-shadow: 0 1px 3px rgba(15, 23, 42, 0.08);
        }
        div[data-testid="stMetricLabel"] p,
        div[data-testid="stMetricLabel"] label {
            color: #475569 !important;
            font-weight: 600 !important;
            font-size: 0.9rem !important;
        }
        div[data-testid="stMetricValue"] > div {
            color: #0f172a !important;
            font-weight: 700 !important;
        }
        div[data-testid="stMetricDelta"] > div {
            color: #1e40af !important;
            font-weight: 600 !important;
        }
        div[data-testid="stMetricDelta"] svg {
            fill: #1e40af !important;
        }
    </style>
    """,
    unsafe_allow_html=True,
)

BASE_DIR = Path(__file__).resolve().parent
EDA_DIR = BASE_DIR / "eda_outputs"
RFM_DIR = BASE_DIR / "rfm_outputs"

CLUSTER_COLORS = {
    "Champions / High-Value": "#2b6cb0",
    "Loyal / Core Repeat": "#2f855a",
    "Recent / Occasional": "#dd6b20",
    "Hibernating / At Risk": "#718096",
}


@st.cache_data
def load_data():
    kpis = pd.read_csv(EDA_DIR / "01_business_overview_kpis.csv")
    monthly = pd.read_csv(EDA_DIR / "02_monthly_performance.csv")
    day_hour = pd.read_csv(EDA_DIR / "02_day_hour_revenue.csv", index_col=0)
    products = pd.read_csv(EDA_DIR / "03_product_performance.csv")
    countries = pd.read_csv(EDA_DIR / "04_country_performance.csv")
    rfm = pd.read_csv(RFM_DIR / "rfm_customer_segments.csv")
    rfm["log_recency"] = np.log1p(rfm["recency"])
    rfm["log_frequency"] = np.log1p(rfm["frequency"])
    rfm["log_monetary"] = np.log1p(rfm["monetary"])
    return kpis, monthly, day_hour, products, countries, rfm


kpis_df, monthly_df, day_hour_df, products_df, countries_df, rfm_df = load_data()

# ---------------------------------------------------------------------------
# Header
# ---------------------------------------------------------------------------
st.title("E-commerce Customer Analytics Dashboard")
st.caption(
    "UCI Online Retail II (Dec 2009 – Dec 2011)  •  779,425 cleaned transactions  •  "
    "5,878 customers  •  MySQL 8.0 + RFM + K-Means (k=4, Silhouette 0.3664)"
)

tab_overview, tab_products, tab_rfm = st.tabs(
    ["Executive Overview", "Products & Markets", "RFM & K-Means Segmentation"]
)

# ===========================================================================
# TAB 1: EXECUTIVE OVERVIEW
# ===========================================================================
with tab_overview:
    total_rev = countries_df["revenue"].sum()
    total_orders = int(countries_df["orders"].sum())
    total_customers = int(len(rfm_df))
    aov = total_rev / total_orders
    repeat_pct = (rfm_df["frequency"] >= 2).mean() * 100

    c1, c2, c3, c4, c5 = st.columns(5)
    c1.metric("Total Gross Revenue", f"£{total_rev / 1e6:.2f}M")
    c2.metric("Unique Orders", f"{total_orders:,}")
    c3.metric("Unique Customers", f"{total_customers:,}")
    c4.metric("Average Order Value", f"£{aov:,.2f}")
    c5.metric("Repeat Customer %", f"{repeat_pct:.1f}%")

    st.markdown("---")
    left, right = st.columns([2.2, 1])

    with left:
        fig_m = make_subplots(specs=[[{"secondary_y": True}]])
        bar_colors = [
            "#a0aec0" if bool(p) else "#2b6cb0" for p in monthly_df["is_partial_month"]
        ]
        fig_m.add_trace(
            go.Bar(
                x=monthly_df["year_month"],
                y=monthly_df["revenue"],
                name="Monthly Revenue (£)",
                marker_color=bar_colors,
                hovertemplate="%{x}<br>Revenue: £%{y:,.2f}<extra></extra>",
            ),
            secondary_y=False,
        )
        fig_m.add_trace(
            go.Scatter(
                x=monthly_df["year_month"],
                y=monthly_df["orders"],
                name="Unique Orders",
                mode="lines+markers",
                line=dict(color="#dd6b20", width=2.4),
                hovertemplate="%{x}<br>Orders: %{y:,}<extra></extra>",
            ),
            secondary_y=True,
        )
        fig_m.update_layout(
            title="Monthly Revenue & Order Trends (Dec 2011 is partial: Dec 1–9)",
            template="plotly_white",
            height=410,
            legend=dict(orientation="h", yanchor="bottom", y=1.02, x=0),
            margin=dict(l=20, r=20, t=60, b=40),
        )
        fig_m.update_yaxes(title_text="Revenue (£)", secondary_y=False)
        fig_m.update_yaxes(title_text="Orders", secondary_y=True)
        st.plotly_chart(fig_m, use_container_width=True)

    with right:
        uk_rev = countries_df.loc[
            countries_df["country"] == "United Kingdom", "revenue"
        ].sum()
        intl_rev = total_rev - uk_rev
        fig_geo = go.Figure(
            go.Pie(
                labels=["United Kingdom", "International (40 markets)"],
                values=[uk_rev, intl_rev],
                hole=0.58,
                marker_colors=["#2b6cb0", "#1a365d"],
                textinfo="percent",
                hovertemplate="%{label}<br>£%{value:,.2f} (%{percent})<extra></extra>",
            )
        )
        fig_geo.update_layout(
            title="UK vs International Revenue",
            template="plotly_white",
            height=410,
            annotations=[
                dict(text=f"£{total_rev/1e6:.2f}M", x=0.5, y=0.5, font_size=18, showarrow=False)
            ],
            legend=dict(orientation="h", yanchor="bottom", y=-0.1, x=0.05),
            margin=dict(l=10, r=10, t=60, b=30),
        )
        st.plotly_chart(fig_geo, use_container_width=True)

    # Day of Week x Hour Heatmap
    fig_hm = go.Figure(
        go.Heatmap(
            z=day_hour_df.values,
            x=[f"{int(c):02d}:00" for c in day_hour_df.columns],
            y=day_hour_df.index.tolist(),
            colorscale="YlGnBu",
            colorbar=dict(title="Revenue (£)"),
            hovertemplate="%{y} at %{x}<br>Revenue: £%{z:,.2f}<extra></extra>",
        )
    )
    fig_hm.update_layout(
        title="Purchasing Seasonality: Revenue by Day of Week & Hour (Peak: Thursday Midday)",
        template="plotly_white",
        height=340,
        margin=dict(l=20, r=20, t=55, b=30),
    )
    st.plotly_chart(fig_hm, use_container_width=True)


# ===========================================================================
# TAB 2: PRODUCTS & MARKETS
# ===========================================================================
with tab_products:
    pcol1, pcol2 = st.columns([1, 2])
    with pcol1:
        top_n = st.slider("Top N Products", min_value=5, max_value=25, value=10, step=1)
        physical_only = st.checkbox("Physical product SKUs only (exclude POST, M, ADJUST)", value=True)
    with pcol2:
        exclude_uk = st.checkbox("Exclude United Kingdom from Country Revenue chart", value=True)
        min_orders_aov = st.slider("Min orders for Country AOV scatter", 1, 100, 20)

    prod_filtered = (
        products_df[products_df["is_physical_product"]].copy()
        if physical_only
        else products_df.copy()
    )

    col_p1, col_p2 = st.columns(2)
    with col_p1:
        top_rev = prod_filtered.nlargest(top_n, "revenue").sort_values("revenue")
        fig_pr = px.bar(
            top_rev,
            x="revenue",
            y="description",
            orientation="h",
            title=f"Top {top_n} Products by Revenue (£)",
            labels={"revenue": "Revenue (£)", "description": ""},
            color_discrete_sequence=["#2b6cb0"],
        )
        fig_pr.update_layout(template="plotly_white", height=420, margin=dict(l=10, r=20, t=50, b=30))
        st.plotly_chart(fig_pr, use_container_width=True)

    with col_p2:
        top_qty = prod_filtered.nlargest(top_n, "quantity_sold").sort_values("quantity_sold")
        fig_pq = px.bar(
            top_qty,
            x="quantity_sold",
            y="description",
            orientation="h",
            title=f"Top {top_n} Products by Quantity Sold",
            labels={"quantity_sold": "Units Sold", "description": ""},
            color_discrete_sequence=["#2f855a"],
        )
        fig_pq.update_layout(template="plotly_white", height=420, margin=dict(l=10, r=20, t=50, b=30))
        st.plotly_chart(fig_pq, use_container_width=True)

    st.markdown("---")
    col_g1, col_g2 = st.columns(2)
    with col_g1:
        c_plot = (
            countries_df[countries_df["country"] != "United Kingdom"].head(10)
            if exclude_uk
            else countries_df.head(10)
        ).sort_values("revenue")
        title_geo = (
            "Top 10 International Markets by Revenue" if exclude_uk else "Top 10 Markets by Revenue"
        )
        fig_c = px.bar(
            c_plot,
            x="revenue",
            y="country",
            orientation="h",
            title=title_geo,
            labels={"revenue": "Revenue (£)", "country": ""},
            color_discrete_sequence=["#319795"],
        )
        fig_c.update_layout(template="plotly_white", height=410, margin=dict(l=10, r=20, t=50, b=30))
        st.plotly_chart(fig_c, use_container_width=True)

    with col_g2:
        aov_df = countries_df[countries_df["orders"] >= min_orders_aov].copy()
        fig_aov = px.scatter(
            aov_df,
            x="orders",
            y="aov",
            size="revenue",
            color="country",
            hover_name="country",
            log_x=True,
            size_max=45,
            title=f"Orders vs Average Order Value (Markets with ≥ {min_orders_aov} Orders)",
            labels={"orders": "Unique Orders (log scale)", "aov": "Average Order Value (£)"},
        )
        fig_aov.update_layout(
            template="plotly_white",
            height=410,
            showlegend=False,
            margin=dict(l=10, r=20, t=50, b=30),
        )
        st.plotly_chart(fig_aov, use_container_width=True)


# ===========================================================================
# TAB 3: RFM & K-MEANS SEGMENTATION
# ===========================================================================
with tab_rfm:
    st.sidebar.header("Segmentation Filters")
    all_clusters = sorted(rfm_df["cluster_label"].unique().tolist())
    sel_clusters = st.sidebar.multiselect(
        "K-Means Cluster", all_clusters, default=all_clusters
    )
    all_segments = sorted(rfm_df["rfm_segment"].unique().tolist())
    sel_segments = st.sidebar.multiselect(
        "RFM Segment", all_segments, default=all_segments
    )
    all_countries = sorted(rfm_df["primary_country"].unique().tolist())
    sel_countries = st.sidebar.multiselect(
        "Primary Country (leave empty for all)", all_countries, default=[]
    )

    filtered = rfm_df[
        rfm_df["cluster_label"].isin(sel_clusters)
        & rfm_df["rfm_segment"].isin(sel_segments)
    ].copy()
    if sel_countries:
        filtered = filtered[filtered["primary_country"].isin(sel_countries)]

    if filtered.empty:
        st.warning("No customers match the selected filters. Adjust sidebar selections.")
    else:
        f_rev = filtered["monetary"].sum()
        f_cust = len(filtered)
        m1, m2, m3, m4 = st.columns(4)
        m1.metric("Filtered Customers", f"{f_cust:,}", f"{f_cust/len(rfm_df)*100:.1f}% of base")
        m2.metric("Filtered Revenue", f"£{f_rev:,.0f}", f"{f_rev/rfm_df['monetary'].sum()*100:.1f}% of total")
        m3.metric("Avg Recency", f"{filtered['recency'].mean():.1f} days")
        m4.metric("Avg Frequency", f"{filtered['frequency'].mean():.2f} orders")

        st.markdown("---")
        r1, r2 = st.columns([1.25, 1])

        with r1:
            fig_3d = px.scatter_3d(
                filtered,
                x="log_recency",
                y="log_frequency",
                z="log_monetary",
                color="cluster_label",
                color_discrete_map=CLUSTER_COLORS,
                opacity=0.68,
                hover_name="customer_id",
                hover_data={
                    "primary_country": True,
                    "recency": True,
                    "frequency": True,
                    "monetary": ":,.2f",
                    "rfm_segment": True,
                    "RFM_code": True,
                    "log_recency": False,
                    "log_frequency": False,
                    "log_monetary": False,
                },
                title="3D K-Means Clusters (Log-Scaled RFM)",
                labels={
                    "log_recency": "log1p(Recency)",
                    "log_frequency": "log1p(Frequency)",
                    "log_monetary": "log1p(Monetary)",
                    "cluster_label": "Cluster",
                },
            )
            fig_3d.update_traces(marker=dict(size=3))
            fig_3d.update_layout(
                template="plotly_white",
                height=470,
                margin=dict(l=0, r=0, b=0, t=50),
                legend=dict(orientation="h", yanchor="bottom", y=-0.05),
            )
            st.plotly_chart(fig_3d, use_container_width=True)

        with r2:
            seg_agg = (
                filtered.groupby("rfm_segment", as_index=False)
                .agg(
                    customers=("customer_id", "count"),
                    total_revenue=("monetary", "sum"),
                    avg_recency=("recency", "mean"),
                    avg_frequency=("frequency", "mean"),
                    avg_monetary=("monetary", "mean"),
                )
            )
            fig_tree = px.treemap(
                seg_agg,
                path=[px.Constant("Selected Customers"), "rfm_segment"],
                values="total_revenue",
                color="avg_recency",
                color_continuous_scale="RdYlGn_r",
                hover_data={
                    "customers": ":,",
                    "avg_recency": ":.1f",
                    "avg_frequency": ":.1f",
                    "avg_monetary": ":,.2f",
                },
                title="RFM Segments (Size = Revenue, Color = Recency)",
            )
            fig_tree.update_layout(
                template="plotly_white",
                height=470,
                margin=dict(l=5, r=5, b=5, t=50),
                coloraxis_colorbar_title="Recency (d)",
            )
            st.plotly_chart(fig_tree, use_container_width=True)

        st.markdown("### Customer Action Table (Sorted by Total Spend)")
        display_cols = [
            "customer_id", "primary_country", "rfm_segment", "cluster_label",
            "recency", "frequency", "monetary", "avg_order_value", "RFM_code",
        ]
        action_df = filtered[display_cols].sort_values("monetary", ascending=False).head(500)
        st.dataframe(action_df, use_container_width=True, height=300)

        csv_bytes = filtered[display_cols].sort_values("monetary", ascending=False).to_csv(index=False).encode("utf-8")
        st.download_button(
            label="Download Filtered Customer List (CSV)",
            data=csv_bytes,
            file_name="filtered_rfm_customers.csv",
            mime="text/csv",
        )
