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

        stage('Validate Project') {
            steps {
                sh '''
                    test -f backend/Dockerfile
                    test -f frontend/Dockerfile
                    test -f docker-compose.yml
                    test -f backend/.dockerignore
                    test -f frontend/.dockerignore
                '''
            }
        }

        stage('Build Backend') {
            steps {
                sh '''
                    docker build \
                        --platform linux/amd64 \
                        --label org.opencontainers.image.revision="$GIT_REVISION" \
                        -t "$BACKEND_IMAGE:$IMAGE_TAG" \
                        ./backend
                '''
            }
        }

        stage('Backend Syntax Check') {
            steps {
                sh '''
                    docker run --rm --network none \
                        --entrypoint node \
                        "$BACKEND_IMAGE:$IMAGE_TAG" \
                        --check server.js
                '''
            }
        }

        stage('Frontend Tests') {
            steps {
                sh '''
                    if git ls-files frontend | grep -Eq '(^|/)__tests__/|[.](test|spec)[.](js|jsx|ts|tsx)$'; then

                        TEST_IMAGE="local/frontend-test:$IMAGE_TAG"

                        trap 'docker image rm "$TEST_IMAGE" >/dev/null 2>&1 || true' EXIT

                        docker build \
                            --target builder \
                            -t "$TEST_IMAGE" \
                            ./frontend

                        docker run --rm \
                            -e CI=true \
                            "$TEST_IMAGE" \
                            npm test -- --watchAll=false --runInBand
                    else
                        echo "No frontend test files found. Tests skipped."
                    fi
                '''
            }
        }

        stage('Build Frontend') {
            steps {
                sh '''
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
    }

    post {
        success {
            echo "CI Pipeline successful! Image tag: ${env.IMAGE_TAG}"
        }

        failure {
            echo 'CI Pipeline failed!'
        }
    }
}