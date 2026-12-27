import csv,re
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from matplotlib.lines import Line2D
base=Path(__file__).parent
rows=list(csv.DictReader((base/'raw_positions.csv').open()))
walls_src=(base/'wall_arena/level.gd').read_text().split('const INNER_WALLS:',1)[1].split('const PLAYER_START:',1)[0]
walls=[tuple(map(float,x)) for x in re.findall(r'Rect2\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)',walls_src)]
assert len(walls)==13
panel_titles=['L01  GWO / Full','L02  DIRECT','L03  Formal OFF','L04  Formal OFF / Slots OFF']
fig,axes=plt.subplots(2,2,figsize=(7.2,5.7),layout='constrained')
for lev,ax in enumerate(axes.flat,1):
    g=[x for x in rows if int(x['level'])==lev and int(x['seed'])==101 and float(x['time_s'])==20.0]
    assert len(g)==8
    for x,y,w,h in walls:
        ax.add_patch(Rectangle((x-680,y-400),w,h,facecolor='#d8dce1',edgecolor='#b4bbc4',linewidth=.5,zorder=1))
    # Plot true centers and a distinct player marker. All panels identical axes/units.
    ex=[float(r['enemy_x'])-680 for r in g];ey=[float(r['enemy_y'])-400 for r in g]
    ax.scatter(ex,ey,s=30,c='#cd5555',edgecolor='#7a2525',linewidth=.4,zorder=3)
    ax.scatter([0],[0],marker='+',s=76,c='#225ca8',linewidths=2,zorder=4)
    ax.set_xlim(-205,205);ax.set_ylim(205,-205);ax.set_aspect('equal')
    ax.set_xticks([-150,0,150]);ax.set_yticks([-150,0,150])
    ax.tick_params(labelsize=8,length=2,pad=2)
    ax.set_title(panel_titles[lev-1],fontsize=9.4,weight='semibold',pad=4)
    ax.grid(True,linewidth=.45,color='#e6e9ed',zorder=0)
    for sp in ax.spines.values():sp.set_color('#aeb7bf');sp.set_linewidth(.65)
fig.legend(handles=[
    Line2D([0],[0],marker='o',color='none',markerfacecolor='#cd5555',markeredgecolor='#7a2525',markersize=5,label='Enemy center'),
    Line2D([0],[0],marker='+',color='none',markeredgecolor='#225ca8',markeredgewidth=2,markersize=7,label='Player'),
    Rectangle((0,0),1,1,facecolor='#d8dce1',edgecolor='#b4bbc4',label='Wall')
],loc='outside lower center',ncol=3,frameon=False,fontsize=8)
fig.savefig(base/'position_comparison.png',dpi=300,bbox_inches='tight',facecolor='white')
