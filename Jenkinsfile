pipeline {
    agent any

    environment {
        BACKEND_IMAGE = 'trangnguyen128/capstone-mern-backend'
        FRONTEND_IMAGE = 'trangnguyen128/capstone-mern-frontend'
    }

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
    }

    stages {

        stage('Checkout') {
            steps {
                checkout scm

                script {
                    env.GIT_REVISION = sh(
                        script: 'git rev-parse HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_TAG = "sha-${env.GIT_REVISION.take(12)}-b${env.BUILD_NUMBER}"
                }

                echo "Image tag: ${env.IMAGE_TAG}"
            }
        }

        stage('Build Backend') {
            steps {
                sh '''
                    test -f backend/.dockerignore

                    docker build \
                        --platform linux/amd64 \
                        --label org.opencontainers.image.revision="$GIT_REVISION" \
                        -t "$BACKEND_IMAGE:$IMAGE_TAG" \
                        ./backend
                '''
            }
        }

        stage('Build Frontend') {
            steps {
                sh '''
                    test -f frontend/.dockerignore

                    docker build \
                        --platform linux/amd64 \
                        --label org.opencontainers.image.revision="$GIT_REVISION" \
                        -t "$FRONTEND_IMAGE:$IMAGE_TAG" \
                        ./frontend
                '''
            }
        }

        stage('Push Docker Images') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'dockerhub-credentials',
                        usernameVariable: 'DOCKER_USER',
                        passwordVariable: 'DOCKER_PAT'
                    )
                ]) {
                    sh '''
                        set +x
                        set -eu

                        export DOCKER_CONFIG="$(mktemp -d)"
                        trap 'rm -rf "$DOCKER_CONFIG"' EXIT

                        printf '%s' "$DOCKER_PAT" | docker login \
                            --username "$DOCKER_USER" \
                            --password-stdin

                        docker push "$BACKEND_IMAGE:$IMAGE_TAG"
                        docker push "$FRONTEND_IMAGE:$IMAGE_TAG"
                    '''
                }
            }
        }

        stage('Deploy & Verify') {
            steps {
                sh '''
                    sudo -n -u ubuntu -H \
                        /usr/local/sbin/capstone-deploy "$IMAGE_TAG"
                '''
            }
        }
    }
}