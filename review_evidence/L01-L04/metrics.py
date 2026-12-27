import csv, math, statistics as st
from collections import defaultdict
from pathlib import Path
base=Path(__file__).parent
rows=list(csv.DictReader((base/'raw_positions.csv').open()))
groups=defaultdict(list)
for r in rows:
 groups[int(r['level']),int(r['seed']),float(r['time_s'])].append(r)
assert len(groups)==80 and all(len(g)==8 for g in groups.values())
metrics=[]
for (lev,seed,time),g in sorted(groups.items()):
 coords=[(float(r['enemy_x']),float(r['enemy_y'])) for r in g]
 p=(float(g[0]['player_x']),float(g[0]['player_y']))
 # One angle for each enemy, including the closest enemy; no coincident center positions in this run.
 ds=[math.dist(c,p) for c in coords]
 if min(ds)<1e-4: print('CENTER COINCIDENCE',lev,seed,time,min(ds))
 ang=sorted(math.degrees(math.atan2(y-p[1],x-p[0]))%360 for x,y in coords)
 gaps=[b-a for a,b in zip(ang,ang[1:])]+[360+ang[0]-ang[-1]]
 nn=[min(math.dist(c,d) for j,d in enumerate(coords) if j!=i) for i,c in enumerate(coords)]
 metrics.append({'level':lev,'seed':seed,'time_s':time,'max_angle_gap_deg':max(gaps),'mean_nearest_neighbor_px':st.mean(nn),'mean_player_distance_px':st.mean(ds),'formal_blended_omega_count':sum(r['formal_blended']=='true' for r in g)})
with (base/'sample_metrics.csv').open('w',newline='') as f:
 w=csv.DictWriter(f,fieldnames=list(metrics[0]));w.writeheader();w.writerows(metrics)
summary=[]
for lev in range(1,5):
 g=[m for m in metrics if m['level']==lev]
 s={'level':lev, 'runs':5,'snapshots':20}
 for k in ['max_angle_gap_deg','mean_nearest_neighbor_px','mean_player_distance_px']:
  s[k]=st.mean(m[k] for m in g)
  s[k+'_min']=min(m[k] for m in g)
  s[k+'_max']=max(m[k] for m in g)
 s['formal_blended_omega_count_total']=sum(m['formal_blended_omega_count'] for m in g)
 summary.append(s)
with (base/'summary.csv').open('w',newline='') as f:
 w=csv.DictWriter(f, fieldnames=list(summary[0]));w.writeheader();w.writerows(summary)
for s in summary: print(s)
for time in (5,10,15,20):
 print('Time',time,[(l,round(st.mean(m['max_angle_gap_deg'] for m in metrics if m['level']==l and m['time_s']==time),2),round(st.mean(m['mean_nearest_neighbor_px'] for m in metrics if m['level']==l and m['time_s']==time),2)) for l in range(1,5)])
# Paired seeds, 4 snapshots averaged per run.
for a,b in [(1,2),(1,3),(3,4)]:
 print('Compare L',a,b)
 for metric in ('max_angle_gap_deg','mean_nearest_neighbor_px'):
  deltas=[st.mean(m[metric] for m in metrics if m['level']==a and m['seed']==seed)-st.mean(m[metric] for m in metrics if m['level']==b and m['seed']==seed) for seed in range(101,106)]
  print(metric, [round(d,2) for d in deltas])
