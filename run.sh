#!/bin/bash

set -e

echo "=== 8차시: 자동 스케일링과 모니터링 실습 스크립트 ==="
echo "슬라이드 내용을 기반으로 단계별 실행합니다."
echo

echo "Step 1: Metrics Server 확인"
echo "슬라이드 1 참고: 모니터링 인프라"
kubectl get deployment metrics-server -n kube-system
kubectl top nodes
kubectl top pods
echo

echo "Step 2: 대상 Deployment 배포"
echo "슬라이드 2 참고: 스케일링 대상 준비"
kubectl apply -f deployment.yaml  # FastAPI 백엔드
kubectl get deployments
kubectl get pods
echo

echo "Step 3: HPA 생성"
echo "슬라이드 3 참고: 오토스케일링 설정"
kubectl apply -f hpa.yaml
kubectl get hpa
kubectl describe hpa fastapi-hpa
echo

echo "Step 4: 메트릭 모니터링"
echo "슬라이드 4 참고: 메트릭 관찰"
kubectl get hpa fastapi-hpa -o yaml
kubectl top pods
echo

echo "Step 5: 부하 테스트로 스케일링 유발"
echo "슬라이드 5 참고: 자동 확장 트리거"
echo "Note: fastapi-service 서비스가 필요합니다. 실제 환경에서는 서비스를 먼저 생성해주세요."
kubectl run load-generator --image=busybox --restart=Never -- sh -c "while true; do wget -q -O- http://fastapi-service; done" 2>/dev/null || true
sleep 60  # 부하 생성 후 대기
kubectl get hpa
kubectl get pods
echo

echo "Step 6: 스케일링 완료 확인"
echo "슬라이드 6 참고: 확장 완료"
kubectl get hpa fastapi-hpa
kubectl get pods -l app=fastapi
kubectl top pods
echo

echo "Step 7: 로드 제너레이터 중지"
echo "슬라이드 7 참고: 부하 감소"
kubectl delete pod load-generator 2>/dev/null || true
sleep 120  # 스케일 다운 대기
kubectl get hpa
kubectl get pods
echo

echo "Step 8: 모니터링 레이블 적용"
echo "슬라이드 8 참고: 모니터링 대상 구분"
kubectl label deployment fastapi-backend monitoring=true 2>/dev/null || true
kubectl get deployments -l monitoring=true
echo

echo "Step 9: Cleanup"
echo "슬라이드 9 참고: 정리"
kubectl delete hpa fastapi-hpa 2>/dev/null || true
kubectl delete -f deployment.yaml 2>/dev/null || true
kubectl get hpa
kubectl get pods
echo

echo "=== 실습 완료 ==="
echo "자동 스케일링과 모니터링 실습 완료"
