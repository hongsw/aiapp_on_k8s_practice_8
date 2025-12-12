# 8차시: 자동 스케일링과 모니터링

## 학습 목적
- HPA(Horizontal Pod Autoscaler)를 통한 자동 스케일링
- 리소스 메트릭 기반 확장/축소
- 모니터링 도구와 메트릭 이해

## 준비사항
- metrics-server 설치 (Minikube에서는 기본적으로 설치됨)
- 대상 Deployment 실행 중
- kubectl 버전 1.23 이상

## 실습 실행 방법

### 1. Metrics Server 확인
```bash
# Metrics Server 설치 상태 확인
kubectl get deployment metrics-server -n kube-system

# 메트릭 수집 확인
kubectl top nodes
kubectl top pods
```

### 2. HPA 생성
```bash
# HPA 생성
kubectl apply -f hpa.yaml

# HPA 상태 확인
kubectl get hpa
kubectl describe hpa fastapi-hpa
kubectl describe hpa streamlit-hpa-custom
```

### 3. 메트릭 기반 스케일링 관찰
```bash
# CPU 부하 테스트 (load generator)
kubectl run load-generator --image=busybox -- sh -c "while true; do wget -q -O- http://fastapi-service/; done"

# HPA 상태 실시간 관찰
kubectl get hpa -w

# 실제 레플리카 수 변화 확인
kubectl get pods -w
```

### 4. 메트릭 확인
```bash
# HPA 메트릭 상태 상세보기
kubectl get hpa fastapi-hpa -o yaml

# 특정 pod의 메트릭
kubectl top pods
```

### 5. 스케일링 임계값 조정
```bash
# CPU 임계값 변경 예시
kubectl edit hpa fastapi-hpa
# spec.metrics[].resource.target.averageUtilization 값 변경
```

### 6. 모니터링 및 라벨링
```bash
# 레이블 추가하여 모니터링 대상 구분
kubectl label deployment fastapi-backend monitoring=true

# 레이블 기반 조회
kubectl get deployments -l monitoring=true
```

### 7. 정리
```bash
kubectl delete -f hpa.yaml
kubectl delete pod load-generator
```

## 주요 개념
- **HPA**: 수평 Pod 오토스케일링, CPU/메모리 메트릭 기반
- **Metrics Server**: 클러스터 메트릭 수집
- **자동 확장**: 과부하나 장애 대응 자동화
- **최적화**: 비용 절감 및 안정성 향상

## 실습 팁
- Load Generator로 부하 테스트 가능
- 실제 운영에서는 Prometheus + Grafana 조합 사용
- 타깃 utilization 값은 애플리케이션 특성에 맞게 조정

## 참고자료
- [Horizontal Pod Autoscaling](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/)
- [Metrics Server](https://github.com/kubernetes-sigs/metrics-server)
- [Monitoring Kubernetes Workloads](https://kubernetes.io/docs/tasks/debug-application-cluster/resource-usage-monitoring/)

## 실습 완료 체크리스트
- [ ] Metrics Server 작동 확인
- [ ] HPA 생성 및 조정
- [ ] 메트릭 기반 스케일링 관찰
- [ ] 부하 테스트 및 자동 확장 확인
- [ ] 모니터링 레이블 적용
- [ ] 비용 최적화 개념 이해
