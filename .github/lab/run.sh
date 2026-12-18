#!/usr/bin/env bash
# 照講義動作 01～29 打一遍；每一步的指令和輸出存在 /tmp/handson
set -u
O=/tmp/handson; mkdir -p $O; S=.github/lab/stages
shot() { node .github/lab/shot.js "$@" || true; }
log() { echo; echo "===== $*"; }
run() { echo "\$ $*"; eval "$@" 2>&1; }
P=http://localhost:9090
q() { curl -s "$P/api/v1/query" --data-urlencode "query=$1"; echo; }
alerts() { curl -s $P/api/v1/rules?type=alert | jq -c '[.data.groups[].rules[] | {name, state, n:(.alerts|length)}]'; }
ts() { date +%H:%M:%S; }

{
log "動作 01 環境"; echo "倉庫：範本 cxcxc-io/cxcxc-monitoring-lab（main 的內容）"; run docker version --format "'Engine {{.Server.Version}}'"; run docker compose version; ls
log "動作 02 compose.yaml（範本原本）"; cat compose.yaml
log "動作 03"; run docker compose up -d; sleep 2; run docker compose ps
log "動作 04"; run "curl -s -o /dev/null -w 'HTTP %{http_code}\n' localhost:8080"
} > $O/1-1.txt
shot http://localhost:8080 $O/prom-1-1-site.png

{
log "動作 05 改 web/default.conf 和 compose.yaml"
cp $S/default.conf-05 web/default.conf; cp $S/compose.yaml-05 compose.yaml
run git diff --stat; run docker compose up -d; sleep 2; run docker compose ps
log "動作 06"; run curl -s localhost:8081/stub_status
log "動作 07 加 cxcxc-exporter"; cp $S/compose.yaml-07 compose.yaml; run git diff --stat
log "動作 08"; run docker compose up -d; sleep 3; run docker compose ps
log "動作 09"; run "curl -s localhost:9113/metrics | grep -E '^nginx_(up|http_requests_total)'"
log "動作 10 當訪客重新整理 5 次前後"; run "curl -s localhost:9113/metrics | grep ^nginx_http_requests_total"
for i in 1 2 3 4 5; do curl -s -o /dev/null localhost:8080; done
run "curl -s localhost:9113/metrics | grep ^nginx_http_requests_total"
} > $O/1-2.txt
shot http://localhost:8081/stub_status $O/prom-1-2-stub-status.png 500 900 300
shot http://localhost:9113/metrics $O/prom-1-2-metrics.png 500 1100 900

{
log "動作 11 新增 prometheus/prometheus.yml"; cp $S/prometheus.yml-11 prometheus/prometheus.yml; cat prometheus/prometheus.yml
log "動作 12 compose 加 cxcxc-prometheus"; cp $S/compose.yaml-12 compose.yaml; run git diff --stat
log "動作 13"; run docker compose up -d; sleep 15; run docker compose ps
log "動作 14 Target health"; curl -s $P/api/v1/targets | jq '.data.activeTargets[] | {scrapeUrl, labels, health, lastError}'
} > $O/2-1.txt
shot "$P/targets" $O/prom-2-1-targets.png 3000

sleep 60   # 讓 Prometheus 先累積一分鐘的數字
{
log "動作 15 nginx_up"; q 'nginx_up'
log "動作 16 nginx_http_requests_total（按兩次 Execute）"; q 'nginx_http_requests_total'; sleep 6; q 'nginx_http_requests_total'
log "動作 17 rate"; q 'rate(nginx_http_requests_total[1m])'
} > $O/2-2.txt
shot "$P/query?g0.expr=nginx_up&g0.tab=table" $O/prom-2-2-up.png 3000
shot "$P/query?g0.expr=rate(nginx_http_requests_total%5B1m%5D)&g0.tab=graph&g0.range_input=15m" $O/prom-2-2-graph-flat.png 4000
{
log "動作 19 連續重新整理 15 次"; for i in $(seq 15); do curl -s -o /dev/null localhost:8080; sleep 0.3; done
sleep 6; q 'rate(nginx_http_requests_total[1m])'
} >> $O/2-2.txt
sleep 10
shot "$P/query?g0.expr=rate(nginx_http_requests_total%5B1m%5D)&g0.tab=graph&g0.range_input=15m" $O/prom-2-2-graph-bump.png 4000
sleep 60; { log "動作 19 一分鐘後"; q 'rate(nginx_http_requests_total[1m])'; } >> $O/2-2.txt

{
log "動作 20 新增 alert-rules.yml"; cp $S/alert-rules.yml-20 prometheus/alert-rules.yml; cat prometheus/alert-rules.yml
log "動作 21 prometheus.yml 加 rule_files"; cp $S/prometheus.yml-21 prometheus/prometheus.yml; run git diff prometheus/prometheus.yml
run docker compose restart cxcxc-prometheus; sleep 8
log "動作 22 Alerts"; alerts
log "動作 23 $(ts)"; run docker compose stop cxcxc-web
} > $O/3-1.txt
shot "$P/alerts" $O/prom-3-1-inactive.png 3000 1280 600
for i in $(seq 1 14); do sleep 5; echo "$(ts) $(alerts)" >> $O/3-1.txt; [ $i = 4 ] && shot "$P/alerts" $O/prom-3-1-pending.png 3000 1280 600; done
shot "$P/alerts" $O/prom-3-1-firing.png 3000 1280 700
{ log "動作 24 $(ts)"; run docker compose start cxcxc-web; } >> $O/3-1.txt
for i in $(seq 1 6); do sleep 5; echo "$(ts) $(alerts)" >> $O/3-1.txt; done

{
log "動作 25 加第二條規則"; cp $S/alert-rules.yml-25 prometheus/alert-rules.yml; run git diff prometheus/alert-rules.yml
run docker compose restart cxcxc-prometheus; sleep 8; alerts
log "動作 26 $(ts) while true; do curl -s -o /dev/null localhost:8080; done"
} > $O/3-2.txt
timeout 110 bash -c 'while true; do curl -s -o /dev/null localhost:8080; done' &
LOOP=$!
for i in $(seq 1 10); do sleep 8; echo "$(ts) rate=$(q 'rate(nginx_http_requests_total[1m])' | jq -r '.data.result[0].value[1]') $(alerts)" >> $O/3-2.txt; [ $i = 4 ] && shot "$P/alerts" $O/prom-3-2-pending.png 3000 1280 700; done
shot "$P/query?g0.expr=rate(nginx_http_requests_total%5B1m%5D)&g0.tab=graph&g0.range_input=15m" $O/prom-3-2-graph-spike.png 4000
shot "$P/alerts" $O/prom-3-2-firing.png 3000 1280 800
wait $LOOP
echo "$(ts) 動作 28 迴圈停了（Ctrl+C）" >> $O/3-2.txt
for i in $(seq 1 12); do sleep 8; echo "$(ts) rate=$(q 'rate(nginx_http_requests_total[1m])' | jq -r '.data.result[0].value[1]') $(alerts)" >> $O/3-2.txt; done
shot "$P/alerts" $O/prom-3-2-back.png 3000 1280 700

# 延伸練習
{
log "延伸 1 門檻改成 1"; sed -i 's/\[1m\]) > 5/[1m]) > 1/' prometheus/alert-rules.yml; run docker compose restart cxcxc-prometheus; sleep 6
echo "$(ts) 每秒約 3 次重新整理，連續 80 秒"
for i in $(seq 240); do curl -s -o /dev/null localhost:8080; sleep 0.33; [ $((i % 30)) = 0 ] && echo "$(ts) rate=$(q 'rate(nginx_http_requests_total[1m])' | jq -r '.data.result[0].value[1]') $(alerts)"; done
sed -i 's/\[1m\]) > 1/[1m]) > 5/' prometheus/alert-rules.yml; run docker compose restart cxcxc-prometheus; sleep 60
log "延伸 2 for 改成 10s"; sed -i 's/for: 30s                  #/for: 10s                  #/' prometheus/alert-rules.yml; grep -n 'for:' prometheus/alert-rules.yml
run docker compose restart cxcxc-prometheus; sleep 8; echo "$(ts) 停網站"; docker compose stop cxcxc-web
for i in $(seq 1 15); do sleep 2; echo "$(ts) $(alerts)"; done
docker compose start cxcxc-web; sed -i 's/for: 10s                  #/for: 30s                  #/' prometheus/alert-rules.yml; run docker compose restart cxcxc-prometheus; sleep 20
log "延伸 3 nginx_connections_active"; q 'nginx_connections_active'
timeout 40 bash -c 'while true; do curl -s -o /dev/null localhost:8080; done' &
timeout 40 bash -c 'while true; do curl -s -o /dev/null localhost:8080; done' &
for i in 1 2 3 4 5; do sleep 6; echo "$(ts) $(q 'nginx_connections_active' | jq -c '.data.result[0].value')"; done; wait
sleep 6; echo "$(ts) 停止後 $(q 'nginx_connections_active' | jq -c '.data.result[0].value')"
log "動作 29"; run docker compose down; run docker ps -a; run docker network ls
log "最後的四份檔案和 solution 比對（去掉註解）"
for p in "compose.yaml solution/compose.yaml" "web/default.conf solution/web/default.conf" "prometheus/prometheus.yml solution/prometheus/prometheus.yml" "prometheus/alert-rules.yml solution/prometheus/alert-rules.yml"; do set -- $p; diff <(sed 's/ *#.*//' $1 | grep -v '^\s*$') <(sed 's/ *#.*//' $2 | grep -v '^\s*$') && echo "$1 一致"; done
} > $O/ext-and-29.txt 2>&1
