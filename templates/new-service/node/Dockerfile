FROM node:26-alpine
WORKDIR /app
ENV NODE_ENV=production
COPY package.json ./
COPY src src
COPY test test
RUN npm test && rm -r test
USER 10001
EXPOSE 8080
CMD ["node", "src/main.js"]
