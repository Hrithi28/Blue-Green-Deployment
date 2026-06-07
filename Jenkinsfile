// ─────────────────────────────────────────────────────────────────────────────
// Jenkinsfile – Blue-Green Deployment Pipeline
// ─────────────────────────────────────────────────────────────────────────────
// Required Jenkins Credentials:
//   DOCKERHUB_CREDS  → Username/Password (Docker Hub login)
//   KUBECONFIG_FILE  → Secret File (kubeconfig for target cluster)
//
// Required Jenkins Plugins:
//   Pipeline, Git, Docker Pipeline, Kubernetes CLI, Credentials Binding
// ─────────────────────────────────────────────────────────────────────────────

pipeline {
    agent any

    environment {
        DOCKER_REGISTRY  = "docker.io"
        DOCKER_IMAGE     = "YOUR_DOCKERHUB_USERNAME/blue-green-app"  // ← update
        IMAGE_TAG        = "${BUILD_NUMBER}"
        K8S_NAMESPACE    = "blue-green"
        APP_NAME         = "webapp"
        HEALTH_URL       = "http://webapp-service.blue-green.svc.cluster.local/health"
    }

    parameters {
        choice(
            name: 'DEPLOY_COLOR',
            choices: ['green', 'blue'],
            description: 'Target deployment slot (deploy new version here)'
        )
        choice(
            name: 'APP_VERSION',
            choices: ['v2', 'v1'],
            description: 'Application version to deploy'
        )
        booleanParam(
            name: 'SKIP_TESTS',
            defaultValue: false,
            description: 'Skip smoke tests (not recommended)'
        )
    }

    options {
        timestamps()
        timeout(time: 30, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    stages {

        // ── Stage 1: Checkout ─────────────────────────────────────────────────
        stage('Checkout') {
            steps {
                echo "📥 Cloning repository..."
                checkout scm
                script {
                    env.GIT_COMMIT_SHORT = sh(
                        script: "git rev-parse --short HEAD",
                        returnStdout: true
                    ).trim()
                    env.FULL_IMAGE_TAG = "${env.DOCKER_IMAGE}:${params.APP_VERSION}-${env.GIT_COMMIT_SHORT}"
                    echo "Git commit: ${env.GIT_COMMIT_SHORT}"
                    echo "Image tag : ${env.FULL_IMAGE_TAG}"
                }
            }
        }

        // ── Stage 2: Build Docker Image ───────────────────────────────────────
        stage('Build Docker Image') {
            steps {
                dir('app') {
                    echo "🐳 Building Docker image..."
                    sh """
                        docker build \
                            --build-arg APP_VERSION=${params.APP_VERSION} \
                            --label git-commit=${env.GIT_COMMIT_SHORT} \
                            --label build-number=${BUILD_NUMBER} \
                            -t ${env.FULL_IMAGE_TAG} \
                            -t ${env.DOCKER_IMAGE}:latest \
                            .
                    """
                }
            }
        }

        // ── Stage 3: Push to Registry ─────────────────────────────────────────
        stage('Push Image') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'DOCKERHUB_CREDS',
                    usernameVariable: 'DOCKER_USER',
                    passwordVariable: 'DOCKER_PASS'
                )]) {
                    sh """
                        echo "${DOCKER_PASS}" | docker login -u "${DOCKER_USER}" --password-stdin
                        docker push ${env.FULL_IMAGE_TAG}
                        docker push ${env.DOCKER_IMAGE}:latest
                        docker logout
                    """
                }
                echo "✅ Image pushed: ${env.FULL_IMAGE_TAG}"
            }
        }

        // ── Stage 4: Deploy to Inactive Slot ──────────────────────────────────
        stage('Deploy to Inactive Slot') {
            steps {
                withCredentials([file(credentialsId: 'KUBECONFIG_FILE', variable: 'KUBECONFIG')]) {
                    script {
                        def color      = params.DEPLOY_COLOR
                        def deployment = "${color}-deployment"

                        echo "🚀 Deploying ${params.APP_VERSION} to [${color}] slot..."

                        sh """
                            kubectl set image deployment/${deployment} \
                                webapp=${env.FULL_IMAGE_TAG} \
                                -n ${K8S_NAMESPACE} \
                                --kubeconfig=${KUBECONFIG}

                            kubectl set env deployment/${deployment} \
                                APP_VERSION=${params.APP_VERSION} \
                                ENV_COLOR=${color} \
                                -n ${K8S_NAMESPACE} \
                                --kubeconfig=${KUBECONFIG}

                            kubectl rollout status deployment/${deployment} \
                                -n ${K8S_NAMESPACE} \
                                --timeout=120s \
                                --kubeconfig=${KUBECONFIG}
                        """

                        echo "✅ Deployment to [${color}] slot complete."
                    }
                }
            }
        }

        // ── Stage 5: Smoke Test ───────────────────────────────────────────────
        stage('Smoke Test') {
            when {
                expression { !params.SKIP_TESTS }
            }
            steps {
                withCredentials([file(credentialsId: 'KUBECONFIG_FILE', variable: 'KUBECONFIG')]) {
                    script {
                        def color = params.DEPLOY_COLOR
                        echo "🔍 Running smoke tests on [${color}] deployment..."

                        def podName = sh(
                            script: """
                                kubectl get pods -n ${K8S_NAMESPACE} \
                                    -l app=${APP_NAME},version=${color} \
                                    -o jsonpath='{.items[0].metadata.name}' \
                                    --kubeconfig=${KUBECONFIG}
                            """,
                            returnStdout: true
                        ).trim()

                        sh """
                            kubectl exec ${podName} -n ${K8S_NAMESPACE} \
                                --kubeconfig=${KUBECONFIG} -- \
                                python -c "
import urllib.request, json, sys
r = urllib.request.urlopen('http://localhost:5000/health')
d = json.loads(r.read())
assert d['status'] == 'healthy', 'Health check failed'
assert d['version'] == '${params.APP_VERSION}', f'Version mismatch: {d[\"version\"]}'
assert d['env'] == '${color}', f'Env mismatch: {d[\"env\"]}'
print('✅ Smoke test passed:', d)
"
                        """
                    }
                }
            }
        }

        // ── Stage 6: Manual Approval Gate ─────────────────────────────────────
        stage('Approval Gate') {
            steps {
                script {
                    def color        = params.DEPLOY_COLOR
                    def otherColor   = (color == 'blue') ? 'green' : 'blue'

                    def userInput = input(
                        message: "Switch live traffic from [${otherColor}] → [${color}]?",
                        ok: 'Yes, Switch Traffic',
                        parameters: [
                            booleanParam(
                                name: 'CONFIRM',
                                defaultValue: false,
                                description: "I confirm: smoke tests passed and [${color}] is ready."
                            )
                        ]
                    )

                    if (!userInput) {
                        error("Traffic switch aborted by operator.")
                    }
                }
            }
        }

        // ── Stage 7: Switch Traffic ────────────────────────────────────────────
        stage('Switch Traffic') {
            steps {
                withCredentials([file(credentialsId: 'KUBECONFIG_FILE', variable: 'KUBECONFIG')]) {
                    script {
                        def color = params.DEPLOY_COLOR
                        echo "🔀 Switching live traffic to [${color}]..."

                        sh """
                            kubectl patch svc ${APP_NAME}-service \
                                -n ${K8S_NAMESPACE} \
                                -p '{"spec":{"selector":{"app":"${APP_NAME}","version":"${color}"}}}' \
                                --kubeconfig=${KUBECONFIG}
                        """

                        // Verify the patch
                        def activeVersion = sh(
                            script: """
                                kubectl get svc ${APP_NAME}-service \
                                    -n ${K8S_NAMESPACE} \
                                    -o jsonpath='{.spec.selector.version}' \
                                    --kubeconfig=${KUBECONFIG}
                            """,
                            returnStdout: true
                        ).trim()

                        if (activeVersion != color) {
                            error("Traffic switch verification failed! Active: ${activeVersion}")
                        }

                        echo "✅ Traffic is now routing to: [${activeVersion}]"
                    }
                }
            }
        }

    }

    // ── Post Actions ───────────────────────────────────────────────────────────
    post {
        success {
            echo """
            ╔══════════════════════════════════════════╗
            ║  ✅  DEPLOYMENT SUCCESSFUL               ║
            ║  Version : ${params.APP_VERSION}          
            ║  Slot    : ${params.DEPLOY_COLOR}         
            ║  Build   : #${BUILD_NUMBER}              ║
            ╚══════════════════════════════════════════╝
            """
        }

        failure {
            echo "❌ Pipeline failed. Initiating rollback..."
            withCredentials([file(credentialsId: 'KUBECONFIG_FILE', variable: 'KUBECONFIG')]) {
                script {
                    def safeColor = (params.DEPLOY_COLOR == 'blue') ? 'green' : 'blue'
                    sh """
                        kubectl patch svc ${APP_NAME}-service \
                            -n ${K8S_NAMESPACE} \
                            -p '{"spec":{"selector":{"app":"${APP_NAME}","version":"${safeColor}"}}}' \
                            --kubeconfig=${KUBECONFIG} || true
                    """
                    echo "🔄 Traffic rolled back to [${safeColor}]"
                }
            }
        }

        always {
            sh "docker rmi ${env.FULL_IMAGE_TAG} || true"
            cleanWs()
        }
    }
}
