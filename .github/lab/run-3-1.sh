#!/usr/bin/env bash
# 補跑 3-1（動作 20～24）：第一次截圖太慢，錯過 Pending，這次每 2 秒記一次狀態
set -u
O=/tmp/handson; mkdir -p $O; S=.github/lab/stages; P=http://localhost:9090
shot() { node .github/lab/shot.js "$@" || true; }
alerts() { curl -s $P/api/v1/rules?type=alert | jq -c '[.data.groups[].rules[] | {name, state, n:(.alerts|length)}]'; }
ts() { date +%H:%M:%S; }
cp $S/default.conf-05 web/default.conf; cp $S/compose.yaml-12 compose.yaml
cp $S/prometheus.yml-21 prometheus/prometheus.yml; cp $S/alert-rules.yml-20 prometheus/alert-rules.yml
{
echo "===== 準備：照 2-1 做完的狀態開起來，加上動作 20、21 的檔案"; docker compose up -d --quiet-pull 2>&1 | grep -E 'Started|Running'; sleep 25
echo "===== 動作 22 $(ts) $(alerts)"
echo "===== 動作 23 $(ts) docker compose stop cxcxc-web"; docker compose stop cxcxc-web 2>&1
T0=$(date +%s)
} > $O/3-1b.txt
shot "$P/alerts" $O/prom-3-1-inactive-b.png 1500 1280 600
for i in $(seq 1 30); do sleep 2; st=$(alerts); echo "$(ts) +$(( $(date +%s)-T0 ))s $st" >> $O/3-1b.txt
  if echo "$st" | grep -q pending && [ ! -f $O/prom-3-1-pending-b.png ]; then shot "$P/alerts" $O/prom-3-1-pending-b.png 1500 1280 700; fi
  if echo "$st" | grep -q firing; then shot "$P/alerts" $O/prom-3-1-firing-b.png 1500 1280 700; break; fi
done
echo "===== 動作 24 $(ts) docker compose start cxcxc-web" >> $O/3-1b.txt; docker compose start cxcxc-web >> $O/3-1b.txt 2>&1; T1=$(date +%s)
for i in $(seq 1 10); do sleep 2; st=$(alerts); echo "$(ts) +$(( $(date +%s)-T1 ))s $st" >> $O/3-1b.txt; echo "$st" | grep -q inactive && break; done
shot "$P/alerts" $O/prom-3-1-back-b.png 1500 1280 600
docker compose down >> $O/3-1b.txt 2>&1
