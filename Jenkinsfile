// Jenkins CI/CD for Aurelia's frontend and three independently built services.
// Configure AWS CLI credentials on the Jenkins agent and create the four ECR repos first.
/*
pipeline {
  agent any
  options { timestamps(); disableConcurrentBuilds(); buildDiscarder(logRotator(numToKeepStr: '20')) }
  environment {
    AWS_REGION = 'eu-west-2'
    AWS_ACCOUNT_ID = credentials('aws-account-id')
    ECR_REGISTRY = "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
    IMAGE_TAG = "build-${BUILD_NUMBER}"
  }
  stages {
    stage('Checkout') { steps { checkout scm } }
    stage('Install and test') {
      steps {
        sh 'node --version'
        sh 'npm ci'
        sh 'npm test'
        sh 'docker compose config --quiet'
      }
    }
    stage('Build containers') {
      steps {
        sh 'docker compose build'
      }
    }
    stage('Authenticate to Amazon ECR') {
      steps {
        sh 'aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"'
      }
    }
    stage('Push versioned images') {
      steps {
        sh '''
          set -eu
          for image in aurelia-frontend aurelia-user-service aurelia-hotel-service aurelia-booking-service; do
            docker tag "$image:local" "$ECR_REGISTRY/$image:$IMAGE_TAG"
            docker tag "$image:local" "$ECR_REGISTRY/$image:latest"
            docker push "$ECR_REGISTRY/$image:$IMAGE_TAG"
            docker push "$ECR_REGISTRY/$image:latest"
          done
        '''
      }
    }
    stage('Deploy to Amazon ECS') {
      when { expression { return env.DEPLOY_TO_ECS == 'true' } }
      steps {
        sh 'bash deployment/update-ecs-services.sh'
      }
    }
  }
  post {
    success { echo "CI succeeded. Published image tag: ${IMAGE_TAG}" }
    failure { echo 'Pipeline failed. Deployment stage is skipped unless all previous stages pass.' }
    always { sh 'docker compose down --remove-orphans || true' }
  }
}
*/





pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Check Node.js') {
            steps {
                sh 'node --version'
                sh 'npm --version'
            }
        }

        stage('Install Dependencies') {
            steps {
                sh 'npm ci'
            }
        }

        stage('Automated Tests') {
            steps {
                sh 'npm test'
            }
        }
    }

    post {
        success {
            echo 'CI Pipeline completed successfully. All tests passed.'
        }

        failure {
            echo 'CI Pipeline failed. Check the console output.'
        }
    }
}
