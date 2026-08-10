# Portfolio Infrastructure with K3s & Terraform

Hetzner dedicated sunucunuzda K3s Kubernetes cluster kurulumu ve yönetimi için Terraform altyapısı.

## 📋 Gereksinimler

- Terraform >= 1.0
- SSH erişimi olan bir Hetzner sunucusu
- SSH private key (`~/.ssh/hetzner-dedicated`)
- kubectl (yerel makinenizde)

## 🚀 Hızlı Başlangıç

### 1. Terraform ile K3s Kurulumu

```bash
# Terraform'u başlat
terraform init

# Kurulumu planla ve kontrol et
terraform plan

# K3s kurulumunu başlat
terraform apply
```

Bu işlem:
- Hetzner sunucunuza SSH ile bağlanır
- K3s'i kurar ve yapılandırır
- Kubeconfig dosyasını `~/.kube/k3s-config` konumuna indirir

### 2. Cluster'a Bağlan

```bash
# Kubectl'i kubeconfig ile kullan
export KUBECONFIG=~/.kube/k3s-config

# Cluster durumunu kontrol et
kubectl get nodes
kubectl cluster-info
```

### 3. Projenizi Deploy Edin

#### Manuel Deploy (Örnek)

```bash
# Namespace oluştur
kubectl create namespace portfolio

# Deployment uygula
kubectl apply -f k8s/example-deployment.yaml

# Pod durumunu kontrol et
kubectl get pods -n portfolio
```

#### Script ile Deploy

```bash
# Deploy scriptini kullan
./scripts/deploy-app.sh portfolio my-app your-registry/app:latest 8080

# Parametreler:
# 1. Namespace (default: default)
# 2. Deployment adı (default: portfolio-app)
# 3. Docker image (default: your-registry/your-app:latest)
# 4. Container port (default: 80)
```

## 📁 Proje Yapısı

```
portfolio-infra/
├── main.tf                          # Ana Terraform konfigürasyonu
├── scripts/
│   ├── install-k3s.sh              # K3s kurulum scripti
│   └── deploy-app.sh               # Uygulama deployment scripti
├── k8s/
│   └── example-deployment.yaml     # Örnek Kubernetes manifest
└── README.md
```

## 🔧 Sunucu Bilgileri

- **IP:** `$SERVER_IP` — gerçek değer `terraform.tfvars` içinde, repoya girmez
- **User:** root
- **SSH Key:** ~/.ssh/hetzner-dedicated

### Manuel SSH Bağlantısı

```bash
ssh -i ~/.ssh/hetzner-dedicated root@$SERVER_IP
```

## 📦 K3s Özellikleri

K3s ile gelen varsayılan özellikler:
- **Traefik** - Ingress Controller
- **ServiceLB** - Load Balancer
- **Local Path Provisioner** - Storage
- **CoreDNS** - DNS
- **Metrics Server** - Resource metrics

## 🌐 Ingress Kullanımı

K3s varsayılan olarak Traefik ingress controller ile gelir:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-app
  annotations:
    kubernetes.io/ingress.class: traefik
spec:
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: my-app
            port:
              number: 80
```

## 🔐 SSL/TLS Sertifikaları (Opsiyonel)

Cert-manager kurarak otomatik SSL sertifikaları alabilirsiniz:

```bash
# Cert-manager kur
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Let's Encrypt ClusterIssuer oluştur
cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: your-email@example.com
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
    - http01:
        ingress:
          class: traefik
EOF
```

## 🔄 Güncelleme ve Yönetim

### K3s'i Güncelleme

```bash
ssh -i ~/.ssh/hetzner-dedicated root@$SERVER_IP
curl -sfL https://get.k3s.io | sh -
```

### K3s'i Kaldırma

```bash
ssh -i ~/.ssh/hetzner-dedicated root@$SERVER_IP
/usr/local/bin/k3s-uninstall.sh
```

### Terraform Destroy

```bash
# Sadece Terraform resource'larını temizler (K3s'i kaldırmaz)
terraform destroy
```

## 📊 Monitoring

### Pod ve Kaynak Durumu

```bash
# Tüm namespace'lerdeki pod'lar
kubectl get pods -A

# Resource kullanımı
kubectl top nodes
kubectl top pods -A

# Logs
kubectl logs -f <pod-name> -n <namespace>
```

## 🐛 Sorun Giderme

### Kubeconfig bağlantı sorunu

```bash
# Kubeconfig'i yeniden indir
ssh -i ~/.ssh/hetzner-dedicated root@$SERVER_IP 'cat /etc/rancher/k3s/k3s.yaml' | \
  sed 's/127.0.0.1/$SERVER_IP/g' > ~/.kube/k3s-config

export KUBECONFIG=~/.kube/k3s-config
```

### K3s servis durumu

```bash
ssh -i ~/.ssh/hetzner-dedicated root@$SERVER_IP
systemctl status k3s
journalctl -u k3s -f
```

## 📝 Notlar

- K3s lightweight bir Kubernetes dağıtımıdır ve production kullanıma uygundur
- Varsayılan olarak `/var/lib/rancher/k3s` dizininde veri saklar
- Traefik ingress controller port 80 ve 443'ü kullanır
- Sunucu firewall ayarlarını kontrol edin (port 6443, 80, 443 açık olmalı)

## 🤝 Katkıda Bulunma

1. Fork edin
2. Feature branch oluşturun (`git checkout -b feature/amazing-feature`)
3. Commit edin (`git commit -m 'Add some amazing feature'`)
4. Push edin (`git push origin feature/amazing-feature`)
5. Pull Request açın

## 📄 Lisans

Bu proje MIT lisansı altındadır.
