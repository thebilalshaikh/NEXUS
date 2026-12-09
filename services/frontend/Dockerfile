FROM node:22-alpine AS build
WORKDIR /src
RUN npm install --no-save react@19.2.4 react-dom@19.2.4 esbuild@0.25.12
COPY App.jsx .
RUN ./node_modules/.bin/esbuild App.jsx --bundle --minify --outfile=app.js
FROM nginxinc/nginx-unprivileged:stable-alpine
COPY index.html /usr/share/nginx/html/
COPY --from=build /src/app.js /usr/share/nginx/html/
USER 101:101
EXPOSE 8080
