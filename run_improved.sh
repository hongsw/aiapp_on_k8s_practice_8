#!/bin/bash

set +e  # 오류가 발생해도 계속 실행

echo "=== 8차시: 자동 스케일링과 모니터링 실습 스크립트 (개선판) ==="
echo "슬라이드 내용을 기반으로 단계별 실행합니다."
echo
echo "학습 목표:"
echo "  - HPA를 통한 자동 스케일링 구현"
echo "  - 메트릭 기반 리소스 관리"
echo "  - 모니터링 시스템 이해"
echo

# 색상 코드
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Step 0: 클러스터 연결 확인
log_info "Step 0: Kubernetes 클러스터 연결 확인"
if kubectl cluster-info &>/dev/null; then
    CLUSTER_UP=1
    log_success "클러스터 연결 상태: 정상"
    kubectl cluster-info | head -1
else
    CLUSTER_UP=0
    log_warning "클러스터 연결 상태: 미연결"
    echo "   Kubernetes 명령어는 시뮬레이션으로 표시됩니다."
    echo "   클러스터 시작: minikube start"
fi
echo

# Step 1: Metrics Server 확인 및 설치
log_info "Step 1: Metrics Server 확인"
echo "슬라이드 1-2 참고: 모니터링 인프라"
echo "----------------------------------------"

if [ $CLUSTER_UP -eq 1 ]; then
    # Metrics Server 상태 확인
    if kubectl get deployment metrics-server -n kube-system &>/dev/null; then
        log_success "Metrics Server가 설치되어 있습니다"
        kubectl get deployment metrics-server -n kube-system

        # 메트릭 수집 확인
        echo
        log_info "노드 메트릭 확인:"
        kubectl top nodes 2>/dev/null || log_warning "메트릭 수집 중... 잠시 기다려주세요"
    else
        log_warning "Metrics Server가 설치되어 있지 않습니다"
        echo "   설치 방법:"
        echo "   1. Minikube: minikube addons enable metrics-server"
        echo "   2. 일반 클러스터: kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml"
        echo
        echo "   또는 다음 명령어 실행:"
        echo "   ./install_metrics_server.sh"

        # 시뮬레이션 모드로 전환
        CLUSTER_UP=0
    fi
else
    echo "시뮬레이션: Metrics Server 확인"
    echo "   예상 출력:"
    echo "   NAME             READY   UP-TO-DATE   AVAILABLE   AGE"
    echo "   metrics-server   1/1     1            1           5m"
fi
echo

# Step 2: 테스트용 Deployment 생성
log_info "Step 2: 테스트용 애플리케이션 배포"
echo "슬라이드 3-4 참고: 스케일링 대상 준비"
echo "----------------------------------------"

# Deployment YAML 생성
cat > test-app-deployment.yaml <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: php-apache
spec:
  replicas: 1
  selector:
    matchLabels:
      app: php-apache
  template:
    metadata:
      labels:
        app: php-apache
    spec:
      containers:
      - name: php-apache
        image: k8s.gcr.io/hpa-example
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: 200m
            memory: 128Mi
          limits:
            cpu: 500m
            memory: 256Mi
---
apiVersion: v1
kind: Service
metadata:
  name: php-apache
spec:
  selector:
    app: php-apache
  ports:
  - port: 80
    targetPort: 80
EOF

if [ $CLUSTER_UP -eq 1 ]; then
    log_info "테스트 애플리케이션 배포 중..."
    kubectl apply -f test-app-deployment.yaml

    echo "배포 상태 확인:"
    kubectl get deployment php-apache
    kubectl get pods -l app=php-apache
else
    echo "시뮬레이션: 테스트 애플리케이션 배포"
    echo "   kubectl apply -f test-app-deployment.yaml"
    echo "   예상 결과: deployment.apps/php-apache created"
    echo "             service/php-apache created"
fi
echo

# Step 3: HPA 생성
log_info "Step 3: Horizontal Pod Autoscaler(HPA) 생성"
echo "슬라이드 5-6 참고: 자동 스케일링 설정"
echo "----------------------------------------"

cat > hpa.yaml <<EOF
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: php-apache-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: php-apache
  minReplicas: 1
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 50
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 70
EOF

log_info "HPA 설정 내용:"
echo "  - 최소 Pod: 1개"
echo "  - 최대 Pod: 10개"
echo "  - CPU 목표: 50% 사용률"
echo "  - Memory 목표: 70% 사용률"
echo

if [ $CLUSTER_UP -eq 1 ]; then
    log_info "HPA 생성 중..."
    kubectl apply -f hpa.yaml

    echo "HPA 상태 확인:"
    kubectl get hpa php-apache-hpa

    # HPA 상세 정보
    echo
    log_info "HPA 상세 정보:"
    kubectl describe hpa php-apache-hpa | head -20
else
    echo "시뮬레이션: HPA 생성"
    echo "   kubectl apply -f hpa.yaml"
    echo "   예상 결과:"
    echo "   NAME             REFERENCE               TARGETS   MINPODS   MAXPODS   REPLICAS"
    echo "   php-apache-hpa   Deployment/php-apache   0%/50%    1         10        1"
fi
echo

# Step 4: 부하 테스트 시뮬레이션
log_info "Step 4: 부하 테스트 및 스케일링 동작 확인"
echo "슬라이드 7 참고: 부하 테스트"
echo "----------------------------------------"

if [ $CLUSTER_UP -eq 1 ]; then
    log_info "부하 생성기 Pod 실행..."

    # 부하 생성 Pod 생성
    kubectl run load-generator \
      --image=busybox \
      --rm \
      --restart=Never \
      --command -- /bin/sh -c "echo '부하 테스트 시작'; for i in \$(seq 1 100); do wget -q -O- http://php-apache; done; echo '부하 테스트 완료'" &

    LOAD_PID=$!

    log_info "스케일링 모니터링 중... (30초)"
    for i in {1..6}; do
        sleep 5
        echo "확인 중... ($i/6)"
        kubectl get hpa php-apache-hpa --no-headers 2>/dev/null || echo "HPA 상태 확인 중..."
        kubectl get pods -l app=php-apache --no-headers | wc -l | xargs echo "현재 Pod 수:"
    done

    # 부하 생성 중지
    kill $LOAD_PID 2>/dev/null
    wait $LOAD_PID 2>/dev/null
else
    echo "시뮬레이션: 부하 테스트"
    echo "   부하 생성 명령어:"
    echo "   kubectl run load-generator --image=busybox --rm --restart=Never \\"
    echo "     --command -- /bin/sh -c 'while true; do wget -q -O- http://php-apache; done'"
    echo
    echo "   예상 스케일링 동작:"
    echo "   시간 0s:  Pod 수: 1, CPU: 0%"
    echo "   시간 30s: Pod 수: 1, CPU: 65%"
    echo "   시간 60s: Pod 수: 3, CPU: 55%"
    echo "   시간 90s: Pod 수: 5, CPU: 45%"
fi
echo

# Step 5: 메트릭 모니터링
log_info "Step 5: 리소스 메트릭 모니터링"
echo "슬라이드 8 참고: 모니터링"
echo "----------------------------------------"

if [ $CLUSTER_UP -eq 1 ]; then
    log_info "현재 리소스 사용량:"

    echo "노드 리소스:"
    kubectl top nodes 2>/dev/null || echo "   메트릭 수집 중..."

    echo
    echo "Pod 리소스:"
    kubectl top pods -l app=php-apache 2>/dev/null || echo "   메트릭 수집 중..."

    echo
    echo "전체 네임스페이스 Top 5 Pod:"
    kubectl top pods --all-namespaces | head -6 2>/dev/null || echo "   메트릭 수집 중..."
else
    echo "시뮬레이션: 메트릭 모니터링"
    echo "   kubectl top nodes"
    echo "   NAME       CPU(cores)   CPU%   MEMORY(bytes)   MEMORY%"
    echo "   minikube   250m         12%    1024Mi          51%"
    echo
    echo "   kubectl top pods -l app=php-apache"
    echo "   NAME                          CPU(cores)   MEMORY(bytes)"
    echo "   php-apache-5d4f5b6d7c-abc12   100m         64Mi"
    echo "   php-apache-5d4f5b6d7c-def34   95m          62Mi"
fi
echo

# Step 6: VPA (Vertical Pod Autoscaler) 소개
log_info "Step 6: VPA (Vertical Pod Autoscaler) 개념"
echo "슬라이드 9 참고: 수직 스케일링"
echo "----------------------------------------"
echo "VPA는 Pod의 리소스 요청/제한을 자동으로 조정합니다."
echo
echo "VPA vs HPA 비교:"
echo "  HPA: Pod 개수를 조정 (수평 스케일링)"
echo "  VPA: Pod 리소스를 조정 (수직 스케일링)"
echo
echo "VPA 설치 (선택사항):"
echo "  git clone https://github.com/kubernetes/autoscaler.git"
echo "  cd autoscaler/vertical-pod-autoscaler"
echo "  ./hack/vpa-up.sh"
echo

# Step 7: 정리
log_info "Step 7: 리소스 정리"
echo "슬라이드 10 참고: 정리"
echo "----------------------------------------"

if [ $CLUSTER_UP -eq 1 ]; then
    log_info "생성된 리소스 정리 중..."
    kubectl delete -f hpa.yaml --ignore-not-found=true
    kubectl delete -f test-app-deployment.yaml --ignore-not-found=true
    kubectl delete pod load-generator --ignore-not-found=true

    echo "남은 리소스 확인:"
    kubectl get hpa
    kubectl get deployment php-apache
else
    echo "시뮬레이션: 리소스 정리"
    echo "   kubectl delete -f hpa.yaml"
    echo "   kubectl delete -f test-app-deployment.yaml"
fi

# 파일 정리
rm -f hpa.yaml test-app-deployment.yaml
echo

echo "=== 실습 완료 ==="
echo "자동 스케일링과 모니터링 실습 완료"
echo
echo "📋 학습 목표 달성 확인:"
echo "  ✅ Metrics Server 이해 및 설치 방법"
echo "  ✅ HPA 생성 및 설정 방법"
echo "  ✅ CPU/Memory 기반 자동 스케일링"
echo "  ✅ 부하 테스트 및 스케일링 동작 확인"
echo "  ✅ 리소스 모니터링 명령어 학습"
echo
echo "💡 핵심 포인트:"
echo "  - HPA는 메트릭 기반으로 Pod 수를 자동 조정"
echo "  - Metrics Server는 HPA의 필수 구성요소"
echo "  - CPU/Memory 외에도 사용자 정의 메트릭 사용 가능"
echo "  - VPA와 HPA는 서로 보완적인 관계"
echo
echo "🚀 추가 학습:"
echo "  - Prometheus + Grafana 모니터링 스택"
echo "  - Custom Metrics API 활용"
echo "  - Cluster Autoscaler (노드 자동 스케일링)"