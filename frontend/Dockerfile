FROM node:24-bookworm-slim AS build

WORKDIR /app

ENV NODE_ENV=development \
    NPM_CONFIG_PRODUCTION=false

COPY package.json package-lock.json ./

RUN npm ci --include=dev --no-audit --no-fund \
    && test -x node_modules/.bin/vue-tsc \
    && test -x node_modules/.bin/vite

COPY . .

ARG VITE_API_BASE_URL=http://localhost:8000
ARG VITE_USE_MOCK_API=false
ARG VITE_AUTO_GUEST_LOGIN=true
ARG VITE_USE_TRUSTED_HEADERS=false
ARG VITE_TRUSTED_ORGANIZATION_ID=b2222222-2222-4222-8222-222222222222
ARG VITE_TRUSTED_USER_ID=a1111111-1111-4111-8111-111111111111
ARG VITE_REQUEST_TIMEOUT_MS=15000

ENV VITE_API_BASE_URL=${VITE_API_BASE_URL} \
    VITE_USE_MOCK_API=${VITE_USE_MOCK_API} \
    VITE_AUTO_GUEST_LOGIN=${VITE_AUTO_GUEST_LOGIN} \
    VITE_USE_TRUSTED_HEADERS=${VITE_USE_TRUSTED_HEADERS} \
    VITE_TRUSTED_ORGANIZATION_ID=${VITE_TRUSTED_ORGANIZATION_ID} \
    VITE_TRUSTED_USER_ID=${VITE_TRUSTED_USER_ID} \
    VITE_REQUEST_TIMEOUT_MS=${VITE_REQUEST_TIMEOUT_MS}

RUN npm run build

FROM nginx:1.27-alpine AS runtime

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
    CMD wget -q -O - http://127.0.0.1/health || exit 1

