#!/usr/bin/env bash
# 跟著講義動作 02～40 依序執行，每個動作的終端機輸出存成 logs/NN.txt
set +e
LOG=/tmp/handson/logs; SHOT=/tmp/handson/shots; mkdir -p "$LOG" "$SHOT"
CUR=""
act(){ CUR="$LOG/$1.txt"; echo "===== 動作 $1 $2 =====" | tee -a "$LOG/all.txt"; : > "$CUR"; }
c(){ echo "\$ $1" | tee -a "$CUR" "$LOG/all.txt"; bash -c "$1" 2>&1 | tee -a "$CUR" "$LOG/all.txt"; }
note(){ echo "# $1" | tee -a "$CUR" "$LOG/all.txt"; }
shot(){ google-chrome --headless=new --no-sandbox --disable-gpu --hide-scrollbars --window-size=1280,800 --screenshot="$SHOT/$2.png" "$1" >/dev/null 2>&1; echo "[screenshot $2.png ← $1]" >> "$CUR"; }
waitfor(){ for i in $(seq 1 120); do curl -sf "$1" >/dev/null && return 0; sleep 2; done; return 1; }

act 02 "確認 Docker 可以用";        c "docker version"
act 03 "拉 Node 環境";              c "docker pull node:22-slim"
act 04 "看映像檔";                  c "docker images"
act 05 "用映像檔跑容器";            c "docker run node:22-slim node -v"
act 06 "看容器狀態";                c "docker ps"; c "docker ps -a"
act 07 "刪掉用完的容器";            c "docker ps -a"
ID=$(docker ps -aq --filter ancestor=node:22-slim | head -1 | cut -c1-4)
c "docker rm $ID"; c "docker ps -a"

act 08 "背景跑 nginx 接 8080";      c "docker run -d --name web -p 8080:80 nginx"; sleep 2; c "docker ps"
act 09 "用瀏覽器打開";              note "（Codespaces 連接埠分頁的替代：用 curl 和無頭瀏覽器開 localhost:8080）"
c "curl -s localhost:8080 | grep -i '<title>\|<h1>'"; shot http://localhost:8080 09-nginx
act 10 "今天先收工";                c "docker stop web"; c "docker ps -a"; c "curl -s -o /dev/null -w '%{http_code}\n' localhost:8080 || true"
act 11 "隔天開回來";                c "docker start web"; sleep 1; c "docker ps"; c "curl -s localhost:8080 | grep -i '<h1>'"

act 12 "看紀錄";                    c "docker logs web"
act 13 "進容器看首頁";              note "（沒有互動終端機，用 docker exec web sh -c 代替 docker exec -it web sh）"
c "docker exec web sh -c 'ls /usr/share/nginx/html'"; c "docker exec web sh -c 'cat /usr/share/nginx/html/index.html'"
act 14 "放施工中頁";                c "docker exec web sh -c 'echo \"<h1>Blog under construction</h1>\" > /usr/share/nginx/html/index.html'"
c "curl -s localhost:8080"; shot http://localhost:8080 14-construction

act 15 "刪掉重開";                  c "docker rm -f web"; c "docker run -d --name web -p 8080:80 nginx"; sleep 1; c "curl -s localhost:8080 | grep -i '<h1>'"
act 16 "主機準備 site";             c "mkdir site"; c "echo '<h1>Hello from site folder</h1>' > site/index.html"; c "ls site"
act 17 "掛載 site";                 c "docker rm -f web"; c "docker run -d --name web -p 8080:80 -v \"\$PWD/site\":/usr/share/nginx/html nginx"; sleep 1; c "curl -s localhost:8080"; shot http://localhost:8080 17-site
act 18 "改外面的檔案";              note "（用 sed 代替在編輯器裡改字）"
c "sed -i 's/Hello from site folder/Hello again/' site/index.html"; c "curl -s localhost:8080"
c "docker rm -f web"; c "docker run -d --name web -p 8080:80 -v \"\$PWD/site\":/usr/share/nginx/html nginx"; sleep 1; c "curl -s localhost:8080"

act 19 "收掉 nginx、看 Dockerfile"; c "docker rm -f web"; c "rm -rf site"; c "cat Dockerfile"
act 20 "建置 v1";                   c "time docker build -t study-blog:v1 ."
act 21 "跑部落格";                  c "docker run -d --name blog -p 8080:8080 study-blog:v1"
waitfor http://localhost:8080; c "docker logs blog | tail -n 15"; shot http://localhost:8080 21-blog

act 22 "看大小";                    c "docker images study-blog"
act 23 "改文章再建置";              F=$(ls content/*.md | grep -v index.md | head -1)
c "echo '' >> \"$F\" && echo '（改一個字測試建置快取）' >> \"$F\""; c "time docker build -t study-blog:v1 . 2>&1 | grep -E 'CACHED|DONE|COPY|RUN' "
act 24 ".dockerignore";             c "printf 'node_modules\npublic\n.git\n.quartz-cache\n' > .dockerignore"; c "cat .dockerignore"
act 25 "Dockerfile.site";           c "cp .github/handson/Dockerfile.site Dockerfile.site"; c "cat Dockerfile.site"
act 26 "建置 v2 比大小";            c "time docker build -f Dockerfile.site -t study-blog:v2 . 2>&1 | grep -vE '^#[0-9]+ (sha256|extracting)'"
if ! docker image inspect study-blog:v2 >/dev/null 2>&1; then
  note "建置失敗：npm ci 要求 package.json 和 package-lock.json 完全一致，範本的 lock 檔過期。改成跟官方 Dockerfile 一樣用 npm install＋npx quartz plugin install 再試一次"
  c "cp .github/handson/Dockerfile.site.fixed Dockerfile.site"; c "cat Dockerfile.site"
  c "time docker build -f Dockerfile.site -t study-blog:v2 . 2>&1 | grep -vE '^#[0-9]+ (sha256|extracting)' | tail -n 40"
fi
c "docker images study-blog"
act 27 "跑正式版";                  c "docker run -d --name site -p 8081:80 study-blog:v2"; waitfor http://localhost:8081; c "curl -s localhost:8081 | grep -o '<title>[^<]*</title>'"; shot http://localhost:8081 27-site-v2

act 29 "登入映像倉庫";              note "（沒有 Docker Hub 帳號，改用 GitHub 的映像倉庫 ghcr.io，用 GitHub Actions 的臨時權杖登入）"
c "echo \"\$GH_TOKEN\" | docker login ghcr.io -u $GH_USER --password-stdin"
act 30 "幫 v2 取帶帳號的名字";      c "docker tag study-blog:v2 ghcr.io/$GH_USER/study-blog:v2"; c "docker images"
act 31 "推上倉庫";                  c "docker push ghcr.io/$GH_USER/study-blog:v2"
act 33 "登出";                      c "docker logout ghcr.io"

act 34 "收掉手動開的容器";          c "docker rm -f blog site"; c "docker ps"
act 35 "compose.yaml";              c "cp .github/handson/compose.yaml compose.yaml"; c "cat compose.yaml"
act 36 "compose up";                c "docker compose up -d"; waitfor http://localhost:8080; c "docker compose logs | tail -n 15"; shot http://localhost:8080 36-writer
act 37 "改文章預覽自己更新";        F=$(ls content/*.md | grep -v index.md | head -1)
c "echo '' >> \"$F\" && echo 'COMPOSE-LIVE-EDIT：這一句是存檔後即時出現的' >> \"$F\""; sleep 15
c "docker compose logs --since 30s | tail -n 10"
c "curl -s localhost:8080/ | grep -c 'COMPOSE-LIVE-EDIT' || true"
c "docker compose exec writer grep -rl COMPOSE-LIVE-EDIT public | head -3"
P=$(basename "$F" .md); U=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1].replace(' ','-').lower()))" "$P")
c "curl -s localhost:8080/$U | grep -o 'COMPOSE-LIVE-EDIT[^<]*' | head -1"; shot "http://localhost:8080/$U" 37-live-edit
act 38 "compose ps";                c "docker compose ps"
act 39 "一行收工";                  c "docker compose down"; c "docker ps -a"
act 40 "清映像檔";                  c "docker images"; c "docker rmi nginx"; c "docker images"
