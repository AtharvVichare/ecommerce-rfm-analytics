"""
Generate interactive Plotly HTML visualizations for RFM & K-Means results.
Reads from d:\\RFM\\rfm_outputs\\ and saves standalone HTML charts you can
open in any browser or embed in a portfolio.
"""
from pathlib import Path
import numpy as np
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
from plotly.subplots import make_subplots

RFM_DIR = Path(r"d:\RFM\rfm_outputs")
rfm = pd.read_csv(RFM_DIR / "rfm_customer_segments.csv")
seg_summary = pd.read_csv(RFM_DIR / "rfm_segment_summary.csv")
cluster_summary = pd.read_csv(RFM_DIR / "kmeans_cluster_summary.csv")

# Consistent color palette matching the notebook and Power BI guide
CLUSTER_COLORS = {
    "Champions / High-Value": "#2b6cb0",
    "Loyal / Core Repeat": "#2f855a",
    "Recent / Occasional": "#dd6b20",
    "Hibernating / At Risk": "#718096",
}

# Log features for smooth 3D visualization
rfm["log_recency"] = np.log1p(rfm["recency"])
rfm["log_frequency"] = np.log1p(rfm["frequency"])
rfm["log_monetary"] = np.log1p(rfm["monetary"])

# ---------------------------------------------------------------------------
# 1. Interactive 3D K-Means Cluster Scatter Plot
# ---------------------------------------------------------------------------
fig_3d = px.scatter_3d(
    rfm,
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
    title="Interactive 3D Customer Segmentation — K-Means Clusters (Log-Scaled RFM)",
    labels={
        "log_recency": "log1p(Recency Days)",
        "log_frequency": "log1p(Frequency Orders)",
        "log_monetary": "log1p(Monetary £)",
        "cluster_label": "K-Means Cluster",
    },
)
fig_3d.update_traces(marker=dict(size=3.2))
fig_3d.update_layout(
    template="plotly_white",
    margin=dict(l=0, r=0, b=0, t=55),
    legend=dict(title="Cluster", itemsizing="constant"),
)
out_3d = RFM_DIR / "rfm_3d_clusters.html"
fig_3d.write_html(out_3d, include_plotlyjs="cdn")
print(f"Saved: {out_3d}")

# ---------------------------------------------------------------------------
# 2. Interactive Treemap of Rule-Based RFM Segments
# ---------------------------------------------------------------------------
fig_tree = px.treemap(
    seg_summary,
    path=[px.Constant("All 5,878 Customers (£17.37M)"), "rfm_segment"],
    values="total_revenue",
    color="avg_recency",
    color_continuous_scale="RdYlGn_r",
    hover_data={
        "customers": ":,",
        "customer_share_pct": ":.1f",
        "revenue_share_pct": ":.1f",
        "avg_recency": ":.1f",
        "avg_frequency": ":.1f",
        "avg_monetary": ":,.2f",
    },
    title="Rule-Based RFM Segments — Sized by Total Revenue (£), Colored by Avg Recency (Days)",
)
fig_tree.update_traces(
    texttemplate="<b>%{label}</b><br>£%{value:,.0f}<br>%{customdata[2]:.1f}% of rev",
    textfont_size=12,
)
fig_tree.update_layout(
    template="plotly_white",
    coloraxis_colorbar_title="Avg Recency<br>(Days)",
    margin=dict(l=10, r=10, b=10, t=55),
)
out_tree = RFM_DIR / "rfm_segments_treemap.html"
fig_tree.write_html(out_tree, include_plotlyjs="cdn")
print(f"Saved: {out_tree}")

# ---------------------------------------------------------------------------
# 3. Interactive Multi-Panel RFM Overview Dashboard
# ---------------------------------------------------------------------------
cs = cluster_summary.sort_values("total_revenue", ascending=False)
ss = seg_summary.sort_values("total_revenue", ascending=True)
rf_heat = (
    rfm.pivot_table(index="R_score", columns="F_score", values="monetary", aggfunc="mean")
    .sort_index(ascending=True)
)

fig_dash = make_subplots(
    rows=1, cols=3,
    column_widths=[0.32, 0.36, 0.32],
    subplot_titles=(
        "K-Means: Customer % vs Revenue %",
        "RFM Segments by Total Revenue (£)",
        "Avg Monetary (£) by R × F Score",
    ),
    horizontal_spacing=0.09,
)

# Panel 1: Cluster Customer % vs Revenue %
fig_dash.add_trace(
    go.Bar(
        name="% of Customers",
        x=cs["cluster_label"],
        y=cs["customer_share_pct"],
        marker_color="#4a5568",
        text=cs["customer_share_pct"].round(1).astype(str) + "%",
        textposition="outside",
    ),
    row=1, col=1,
)
fig_dash.add_trace(
    go.Bar(
        name="% of Revenue",
        x=cs["cluster_label"],
        y=cs["revenue_share_pct"],
        marker_color="#2b6cb0",
        text=cs["revenue_share_pct"].round(1).astype(str) + "%",
        textposition="outside",
    ),
    row=1, col=1,
)

# Panel 2: RFM Segment Revenue Horizontal Bar
fig_dash.add_trace(
    go.Bar(
        name="Segment Revenue (£)",
        x=ss["total_revenue"],
        y=ss["rfm_segment"],
        orientation="h",
        marker_color="#319795",
        showlegend=False,
        hovertemplate="%{y}<br>Revenue: £%{x:,.2f}<extra></extra>",
    ),
    row=1, col=2,
)

# Panel 3: R × F Heatmap
fig_dash.add_trace(
    go.Heatmap(
        z=rf_heat.values,
        x=[f"F{c}" for c in rf_heat.columns],
        y=[f"R{r}" for r in rf_heat.index],
        colorscale="YlGnBu",
        colorbar=dict(title="Avg £", len=0.85, x=1.02),
        text=np.round(rf_heat.values, 0),
        texttemplate="£%{text:,.0f}",
        hovertemplate="R=%{y}, F=%{x}<br>Avg Monetary: £%{z:,.2f}<extra></extra>",
    ),
    row=1, col=3,
)

fig_dash.update_layout(
    template="plotly_white",
    barmode="group",
    height=520,
    width=1450,
    title_text="RFM & K-Means Customer Segmentation Overview",
    legend=dict(orientation="h", yanchor="bottom", y=1.06, xanchor="left", x=0),
    margin=dict(l=40, r=60, b=70, t=95),
)
fig_dash.update_xaxes(tickangle=-20, row=1, col=1)
fig_dash.update_yaxes(title_text="Share (%)", range=[0, 88], row=1, col=1)
fig_dash.update_xaxes(title_text="Total Revenue (£)", row=1, col=2)

out_dash = RFM_DIR / "rfm_dashboard_overview.html"
fig_dash.write_html(out_dash, include_plotlyjs="cdn")
print(f"Saved: {out_dash}")
