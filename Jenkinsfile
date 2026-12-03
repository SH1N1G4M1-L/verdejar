pipeline {
    agent { label 'devops' }

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout()
    }

    stages {
        stage('Obter codigo (SCM)') {
            steps { checkout scm }
        }

        stage('Validar HTML') {
            steps { sh 'htmlhint --config .htmlhintrc "site/**/*.html"' }
        }

        stage('Analise SonarQube') {
            steps {
                withSonarQubeEnv('sonarqube') {
                    sh 'SONAR_TOKEN="$SONAR_AUTH_TOKEN" sonar-scanner-npm'
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Terraform: validar e planejar') {
            environment {
                CLOUDFLARE_API_TOKEN = credentials('cloudflare-token')
                TF_VAR_account_id    = credentials('cloudflare-account-id')
            }
            steps {
                dir('terraform') {
                    sh 'terraform init -input=false'
                    sh 'terraform fmt -check -diff'
                    sh 'terraform validate'
                    sh 'terraform plan -input=false -out=tfplan'
                }
            }
        }

        stage('Aprovacao') {
            steps {
                timeout(time: 30, unit: 'MINUTES') {
                    input message: 'Revisou o plano no log? Aplicar a infraestrutura e publicar?', ok: 'Aprovar'
                }
            }
        }

        stage('Terraform: aplicar') {
            environment {
                CLOUDFLARE_API_TOKEN = credentials('cloudflare-token')
                TF_VAR_account_id    = credentials('cloudflare-account-id')
            }
            steps {
                dir('terraform') {
                    sh 'terraform apply -input=false tfplan'
                }
            }
        }

        stage('Publicar (Wrangler)') {
            environment {
                CLOUDFLARE_API_TOKEN  = credentials('cloudflare-token')
                CLOUDFLARE_ACCOUNT_ID = credentials('cloudflare-account-id')
            }
            steps {
                sh '''
                    PROJETO=$(terraform -chdir=terraform output -raw project_name)
                    wrangler pages deploy site --project-name="$PROJETO" --branch=main --commit-dirty=true
                    echo "Endereco do site:"
                    terraform -chdir=terraform output -raw site_url
                '''
            }
        }
    }

    post {
        always  { sh 'rm -f terraform/tfplan' }
        success { echo 'Publicado. Abra o site e teste as paginas e os links.' }
        failure { echo 'Falhou. Procure no log a primeira etapa com erro.' }
    }
}
