FROM node:24-bookworm-slim
RUN apt-get update && apt-get install -y openssl ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /srv
COPY package*.json ./
COPY prisma prisma
RUN npm ci && npx prisma generate
COPY *.ts tsconfig.json ./
RUN npx tsc --noEmit false --outDir dist
ENV HOST=0.0.0.0
USER node
EXPOSE 3000
CMD ["sh","-c","npx prisma migrate deploy && node dist/main.js"]
