# Verdejar Jardins - DevOps na prática

Site estático de uma empresa fictícia, publicado no Cloudflare Pages por uma pipeline Jenkins.

Integrantes: Vinícius (SH1N1G4M1-L) e PREENCHER nome do colega
Site publicado: https://verdejar-vinicius.pages.dev

## Fluxo
Branch -> Pull Request com revisão -> main -> Jenkins: SCM, HTMLHint, SonarQube, Quality Gate,
Terraform (fmt, validate, plan), aprovação, apply e Wrangler.

## Docker
| Contêiner | Imagem | Função | Porta no computador | Volumes |
|---|---|---|---|---|
| jenkins | jenkins/jenkins:lts-jdk21 + plugins | Controlador: orquestra a pipeline | 8080 (ou JENKINS_PORT do .env) | jenkins_home (jobs, histórico, plugins) |
| agent | jenkins/inbound-agent + Node, Terraform, HTMLHint, Wrangler, scanner | Executa as etapas | nenhuma (conecta ao Jenkins por WebSocket) | agent_work (workspace), terraform_state (state) |
| sonarqube | sonarqube:community | Análise de código e Quality Gate | 9000 | sonar_data, sonar_extensions, sonar_logs |

As portas aceitam conexões apenas do próprio computador (127.0.0.1). Dentro da rede do Compose,
os contêineres se encontram pelo nome do serviço. `docker compose down` mantém os volumes;
**não use `down -v`**, pois apaga os dados, inclusive o state.

## SonarQube
A pipeline **bloqueia** a publicação se o Quality Gate reprovar (`waitForQualityGate abortPipeline: true`).
O SonarQube avisa o Jenkins por webhook. O contêiner sobe com `SONAR_VALIDATEWEBHOOKS=false`,
porque as versões novas bloqueiam webhook para endereços internos da rede Docker.

## Terraform
- **Recurso gerenciado:** `cloudflare_pages_project.site`, o projeto de hospedagem no Cloudflare Pages.
- **plan x apply:** `plan` compara código, state e infraestrutura real e mostra o que mudaria; `apply` executa as mudanças. A pipeline aplica exatamente o plano salvo e aprovado.
- **State:** arquivo `/home/jenkins/tfstate/verdejar.tfstate`, no volume Docker `verdejar_terraform_state`. Não vai para o Git.
- **Mudança só no HTML:** o Terraform gerencia o projeto de hospedagem, não o conteúdo dos arquivos. Quem envia o HTML é o Wrangler, por isso o plano pode mostrar "No changes".

## DevOps neste projeto
- **Fluxo contínuo:** da branch até a publicação pelo mesmo caminho.
- **Feedback frequente:** revisão no PR, HTMLHint, Quality Gate e plano antes de aplicar.
- **Aprendizado com erros:** ver docs/REGISTRO-FALHA.md.
