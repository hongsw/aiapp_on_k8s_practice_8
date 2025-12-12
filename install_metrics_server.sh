#!/bin/bash

echo "=== Metrics Server 설치 스크립트 ==="
echo "HPA(Horizontal Pod Autoscaler) 사용을 위한 필수 구성요소"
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

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 1. 클러스터 상태 확인
log_info "Kubernetes 클러스터 상태 확인 중..."
if kubectl cluster-info &>/dev/null; then
    log_success "클러스터 연결 확인됨"
    CLUSTER_TYPE=$(kubectl version -o json 2>/dev/null | grep -o '"gitVersion":"[^"]*"' | head -1 | cut -d'"' -f4)
    log_info "클러스터 버전: $CLUSTER_TYPE"
else
    log_error "클러스터가 실행 중이 아닙니다. 먼저 minikube start를 실행하세요."
    exit 1
fi

# 2. Minikube 환경인지 확인
if minikube status &>/dev/null; then
    log_info "Minikube 환경 감지됨"

    # Minikube에서 metrics-server 애드온 활성화
    log_info "Minikube metrics-server 애드온 활성화 중..."
    minikube addons enable metrics-server

    if [ $? -eq 0 ]; then
        log_success "Metrics Server 애드온 활성화 완료"
    else
        log_error "Metrics Server 애드온 활성화 실패"
        exit 1
    fi

    # 애드온 상태 확인
    log_info "활성화된 애드온 확인:"
    minikube addons list | grep metrics-server

else
    log_info "일반 Kubernetes 클러스터 환경"

    # 일반 클러스터용 Metrics Server 설치
    log_info "Metrics Server 매니페스트 다운로드 및 설치 중..."

    # 최신 버전의 metrics-server 설치
    kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

    # Minikube가 아닌 환경에서는 추가 설정이 필요할 수 있음
    log_warning "일반 클러스터에서는 추가 설정이 필요할 수 있습니다:"
    log_warning "  - TLS 인증서 설정"
    log_warning "  - --kubelet-insecure-tls 플래그 추가 (테스트 환경)"
fi

# 3. Metrics Server 배포 대기
log_info "Metrics Server 배포 대기 중 (최대 60초)..."
kubectl wait --for=condition=ready pod \
  -l k8s-app=metrics-server \
  -n kube-system \
  --timeout=60s

if [ $? -eq 0 ]; then
    log_success "Metrics Server Pod가 준비되었습니다"
else
    log_warning "Metrics Server Pod 준비 시간 초과"
    log_info "수동으로 상태를 확인하세요: kubectl get pods -n kube-system | grep metrics"
fi

# 4. Metrics Server 상태 확인
log_info "Metrics Server 배포 상태 확인:"
kubectl get deployment metrics-server -n kube-system

log_info "Metrics Server Pod 상태:"
kubectl get pods -n kube-system | grep metrics

# 5. 메트릭 수집 대기 (약 1분 소요)
log_info "메트릭 수집 대기 중... (약 30초)"
sleep 30

# 6. 노드 메트릭 테스트
log_info "노드 메트릭 테스트:"
if kubectl top nodes &>/dev/null; then
    kubectl top nodes
    log_success "노드 메트릭 수집 정상 작동"
else
    log_warning "아직 노드 메트릭을 사용할 수 없습니다. 잠시 후 다시 시도하세요."
fi

# 7. Pod 메트릭 테스트
log_info "Pod 메트릭 테스트:"
if kubectl top pods --all-namespaces | head -5 &>/dev/null; then
    kubectl top pods --all-namespaces | head -5
    log_success "Pod 메트릭 수집 정상 작동"
else
    log_warning "아직 Pod 메트릭을 사용할 수 없습니다."
fi

echo
log_success "=== Metrics Server 설치 완료 ==="
echo
echo "다음 명령어로 메트릭을 확인할 수 있습니다:"
echo "  kubectl top nodes                    # 노드 리소스 사용량"
echo "  kubectl top pods                     # Pod 리소스 사용량"
echo "  kubectl top pods --all-namespaces    # 모든 네임스페이스 Pod 리소스"
echo
echo "HPA 사용 준비가 완료되었습니다!"
echo "이제 8차시 run.sh를 다시 실행할 수 있습니다."