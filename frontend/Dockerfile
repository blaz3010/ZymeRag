# ---- Build Stage ----
FROM node:20-alpine AS builder

WORKDIR /app

# Install dependencies
COPY package.json package-lock.json ./
RUN npm ci

# Copy source code and build
COPY . .
ARG VITE_API_URL
ENV VITE_API_URL=${VITE_API_URL}
RUN npm run build

# ---- Production Stage ----
FROM nginx:alpine AS production

# Copy built assets from builder (vite outputs to ../static)
COPY --from=builder /static /usr/share/nginx/html

# Copy nginx configuration
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

# Add health check endpoint
RUN echo 'location /health { return 200 "healthy\n"; add_header Content-Type text/plain; }' > /etc/nginx/conf.d/health.conf

CMD ["nginx", "-g", "daemon off;"]

# ---- Development Stage ----
FROM node:20-alpine AS development

WORKDIR /app

# Install dependencies
COPY package.json package-lock.json ./
RUN npm ci

# Copy source code
COPY . .

EXPOSE 5173

# Run Vite dev server with host=true for external access
CMD ["npm", "run", "dev", "--", "--host", "0.0.0.0"]