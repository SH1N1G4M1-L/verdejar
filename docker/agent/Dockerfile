FROM node:22-bookworm-slim AS node
FROM hashicorp/terraform:1.9 AS terraform

FROM jenkins/inbound-agent:latest-jdk21
USER root
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm
COPY --from=terraform /bin/terraform /usr/local/bin/terraform
RUN npm install -g htmlhint@1.9.2 wrangler@4.170.0 @sonar/scan@5.1.0
RUN mkdir -p /home/jenkins/tfstate /home/jenkins/agent && chown -R jenkins:jenkins /home/jenkins
USER jenkins
