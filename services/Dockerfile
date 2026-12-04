FROM node:22-alpine
WORKDIR /app
ARG SERVICE_NAME
ENV NODE_ENV=production
ENV PORT=3000
COPY services/ ./services/
ENV SERVICE_NAME=${SERVICE_NAME}
EXPOSE 3000
CMD ["sh", "-c", "node services/${SERVICE_NAME}/server.js"]
