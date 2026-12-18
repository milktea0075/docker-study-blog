#!/usr/bin/env bash
set +e
LOG=/tmp/handson/logs; SHOT=/tmp/handson/shots; mkdir -p "$LOG" "$SHOT"
act(){ CUR="$LOG/$1.txt"; echo "===== 動作 $1 $2 =====" | tee -a "$LOG/all.txt"; : > "$CUR"; }
c(){ echo "\$ $1" | tee -a "$CUR" "$LOG/all.txt"; bash -c "$1" 2>&1 | tee -a "$CUR" "$LOG/all.txt"; }
note(){ echo "# $1" | tee -a "$CUR" "$LOG/all.txt"; }
shot(){ google-chrome --headless=new --no-sandbox --disable-gpu --hide-scrollbars --window-size=1280,800 --screenshot="$SHOT/$2.png" "$1" >/dev/null 2>&1; }
U=.github/unit5
# 前置：講義說接著前面的練習做，所以先補上 3-2 的 .dockerignore
printf 'node_modules\npublic\n.git\n.quartz-cache\n' > .dockerignore

act 41 "貼上網站設定與新文章"
c "mkdir web"; c "cp $U/default.conf web/default.conf && cat web/default.conf"
c "cp $U/cloud-ai-big-picture.md content/cloud-ai-big-picture.md && head -5 content/cloud-ai-big-picture.md"
act 42 "只有一個 FROM 的 Dockerfile"
c "cp $U/Dockerfile.v1 web/Dockerfile && cat web/Dockerfile"
c "docker build -t cxcxc-web:v1 -f web/Dockerfile . 2>&1 | grep -vE '^#[0-9]+ (sha256|extracting)'"
c "docker run -d --name cxcxc-web -p 8080:80 cxcxc-web:v1"; sleep 2
c "curl localhost:8080/healthz"; c "curl -s localhost:8080/cloud-ai-big-picture.md | head -12"
c "curl -s localhost:8080/ | grep -o '<title>[^<]*</title>'"; shot http://localhost:8080/cloud-ai-big-picture.md 42-raw-md
act 43 "加上第二個 FROM"
c "docker rm -f cxcxc-web"; c "cp $U/Dockerfile.v2 web/Dockerfile && cat web/Dockerfile"
c "docker build -t cxcxc-web:v2 -f web/Dockerfile . 2>&1 | grep -vE '^#[0-9]+ (sha256|extracting)' | tail -n 30"
if ! docker image inspect cxcxc-web:v2 >/dev/null 2>&1; then
  note "npm ci 失敗（範本 lock 檔和 package.json 不同步，跟 3-2 一樣），改用 npm install＋npx quartz plugin install 再建一次"
  c "cp $U/Dockerfile.v2.fixed web/Dockerfile && cat web/Dockerfile"
  c "docker build -t cxcxc-web:v2 -f web/Dockerfile . 2>&1 | grep -vE '^#[0-9]+ (sha256|extracting)' | tail -n 25"
fi
c "docker run -d --name cxcxc-web -p 8080:80 cxcxc-web:v2"; sleep 2
c "curl localhost:8080/healthz"
c "curl -s localhost:8080/cloud-ai-big-picture | grep -o '<title>[^<]*</title>' | head -1"
c "curl -s -o /dev/null -w '%{http_code}\n' localhost:8080/cloud-ai-big-picture"
c "docker images cxcxc-web"
shot http://localhost:8080/ 43-home; shot http://localhost:8080/cloud-ai-big-picture 43-article
act 44 "讀懂 Quartz 附的 Dockerfile"; c "cat Dockerfile"

act 45 "放兩個服務的編排檔"; c "docker rm -f cxcxc-web"; c "cp $U/compose.cxcxc.yaml compose.cxcxc.yaml && cat compose.cxcxc.yaml"
act 46 "一起開起來"; c "docker compose -f compose.cxcxc.yaml up -d 2>&1 | grep -vE '^#[0-9]+ ' | tail -n 15"; c "docker compose -f compose.cxcxc.yaml ps"
sleep 25
act 47 "看檢查服務的紀錄"; c "docker compose -f compose.cxcxc.yaml logs cxcxc-checker"
act 48 "改用服務名字"; c "sed -i 's#http://localhost:8080/healthz#http://cxcxc-web/healthz#' compose.cxcxc.yaml && grep command compose.cxcxc.yaml"
c "docker compose -f compose.cxcxc.yaml up -d"; sleep 25
c "docker compose -f compose.cxcxc.yaml logs cxcxc-checker | tail -n 4"; c "docker network ls"
act 49 "網站停掉，檢查服務馬上知道"
c "docker compose -f compose.cxcxc.yaml stop cxcxc-web"; sleep 25
c "docker compose -f compose.cxcxc.yaml logs cxcxc-checker | tail -n 4"
c "docker compose -f compose.cxcxc.yaml start cxcxc-web"; sleep 25
c "docker compose -f compose.cxcxc.yaml logs cxcxc-checker | tail -n 4"
act 50 "一行收工"; c "time docker compose -f compose.cxcxc.yaml down"; c "docker ps -a"; c "docker network ls"
