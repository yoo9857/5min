# 게임 서버 이미지. 빌드는 저장소 뿌리에서 (게임 데이터를 함께 담는다):
#   docker build -f server/Dockerfile -t 5min-server .
FROM node:22-slim
ENV NODE_ENV=production DATA_DIR=/data HOST=0.0.0.0 PORT=8787
WORKDIR /app
COPY server/package.json server/package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force
COPY server/src ./src
COPY server/migrations ./migrations
COPY server/admin ./admin
# 게임과 같은 표 · 설정 (data/source 를 고치고 빌드한 결과)
COPY data/generated /data/data/generated
COPY data/config/balance.json /data/data/config/balance.json
USER node
EXPOSE 8787
HEALTHCHECK --interval=30s --timeout=5s --retries=3 CMD node -e "fetch('http://127.0.0.1:8787/v1/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
CMD ["node", "src/main.ts"]
