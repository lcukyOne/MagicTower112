import re
# --- 地图 ---
s=open('Data/MapData.swift').read()
i=s.index('static let floors'); j=s.index('static let initPos')
rows=[list(map(int,re.findall(r'\d+',m))) for m in re.findall(r'\[([^\[\]]+)\]', s[i:j])]
rows=[r for r in rows if len(r)==11]
floors=[rows[k*11:(k+1)*11] for k in range(len(rows)//11)]

# --- 怪物 ---
t=open('Data/MonsterTable.swift').read()
mons={}
for m in re.finditer(r'tileID: (\d+), name: "([^"]+)", hp: (\d+), atk: (\d+), def: (\d+), money: (\d+), exp: (\d+)', t):
    tid,name,hp,atk,df,money,exp=m.groups()
    mons[int(tid)]={"name":name,"hp":int(hp),"atk":int(atk),"def":int(df),"money":int(money),"exp":int(exp)}
# 魔龙真身（我们自定，覆盖 198）
mons[198]={"name":"魔龙","hp":15000,"atk":1100,"def":700,"money":400,"exp":400}

ITEM={'9':('def',3),'10':('atk',3),'11':('hp',200),'12':('hp',500),
      '30':('atkdef',7),'31':('atkdef',21),'71':('atk',10),'73':('atk',30),'75':('atk',120),
      '76':('def',10),'78':('def',30),'80':('def',120),'36':('key',1),'39':('money',300)}

GOLD_PER_POINT=5.0        # 11 层商店：100 金 20 点
EXP_PER_POINT=95/17       # 13 层老人：95 经验 17 点

print("层 | 怪 | 该层金币 | 该层经验 | 最强怪(攻/防) | 累计金 | 累计经 | 可得总点数 | 需要(攻+防) | 余量")
cum_gold=cum_exp=0; item_atk=item_def=0; item_hp=0
rowsout=[]
for f in range(27):
    grid=floors[f]
    g=e=0; need_a=0; need_d=0; strongest=None
    for r in range(11):
        for c in range(11):
            tid=grid[r][c]
            if tid in mons:
                mm=mons[tid]; g+=mm['money']; e+=mm['exp']
                need_a=max(need_a, mm['def']+1)      # 破防
                need_d=max(need_d, mm['atk'])        # 无伤
                if strongest is None or mm['atk']>strongest['atk']: strongest=mm
            elif str(tid) in ITEM:
                kind,val=ITEM[str(tid)]
                if kind=='atk': item_atk+=val
                elif kind=='def': item_def+=val
                elif kind=='atkdef': item_atk+=val; item_def+=val
                elif kind=='hp': item_hp+=val
    cum_gold+=g; cum_exp+=e
    points=cum_gold/GOLD_PER_POINT + cum_exp/EXP_PER_POINT
    avail_a=10+item_atk; avail_d=10+item_def
    # 需求：攻要到 need_a，防要到 need_d，共用一份点数
    need_points=max(0,need_a-avail_a)+max(0,need_d-avail_d)
    slack=points-need_points
    rowsout.append((f,strongest,g,e,cum_gold,cum_exp,points,need_points,slack,need_a,need_d,avail_a,avail_d))
    print(f"{f:2d} | {sum(1 for r in grid for x in r if x in mons):2d} | {g:6d} | {e:6d} | "
          f"{(strongest['name'] if strongest else '-'):>6s}({need_d:4d}/{need_a-1:4d}) | {cum_gold:6d} | {cum_exp:5d} | "
          f"{points:7.0f} | {need_points:6.0f} | {'✅' if slack>=0 else '❌'} {slack:+.0f}")

print("\n道具合计：攻 +%d 防 +%d 血 +%d" % (item_atk,item_def,item_hp))
print("总金币 %d  总经验 %d" % (cum_gold,cum_exp))
print("极限点数 = %d 金/5 + %d 经/%.2f = %.0f 点（可全砸攻或全砸防，或分摊）" % (cum_gold,cum_exp,EXP_PER_POINT,cum_gold/GOLD_PER_POINT+cum_exp/EXP_PER_POINT))
