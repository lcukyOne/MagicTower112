import re
s=open('Data/MapData.swift').read()
i=s.index('static let floors'); j=s.index('static let initPos')
body=s[i:j]
# 拆 27 层：每层 11 个 [ ... ] 行
rows=[list(map(int,re.findall(r'\d+',m))) for m in re.findall(r'\[([^\[\]]+)\]', body)]
rows=[r for r in rows if len(r)==11]
floors=[rows[k*11:(k+1)*11] for k in range(len(rows)//11)]
print("层数", len(floors))
from collections import Counter
tot=Counter()
for f in floors:
    for r in f: tot.update(r)
for tid in [6,7,8,2,3,4,1,5,9,10,11,12,71,73,75,76,78,80,30,31,32,33,34,35,36,38,39,202,203]:
    print(f"t{tid}: {tot[tid]}")
mons={40:0}
for tid in range(40,71):
    if tot[tid]: print("怪", tid, tot[tid])
