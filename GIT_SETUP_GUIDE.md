# BookTracker-iOS - Git Entegrasyonu Rehberi

**Tarih:** 23 Kasım 2025  
**Aşama:** Git Setup Öncesi  

---

## 🚀 Başlamadan Önce Kontrol Listesi

Aşağıdaki komutları çalıştırmadan önce bunu kontrol edin:

```bash
# Git yüklü mü?
git --version

# SSH key var mı?
ssh -T git@github.com

# GitHub hesabı yapılandırıldı mı?
git config --global user.name
git config --global user.email
```

---

## 📋 Git Entegrasyonu Adımları

### Adım 1: Repository Yapılandırması

```bash
# Mevcut dizinde init yap
cd d:\BookTracker\BookTracker-iOS
git init

# Git kullanıcısını ayarla (ilk kez kullanıyorsan)
git config user.name "Adın"
git config user.email "email@example.com"

# Global olarak ayarlamak için:
git config --global user.name "Adın"
git config --global user.email "email@example.com"
```

### Adım 2: Tüm Dosyaları Staging Area'ya Ekle

```bash
# Tüm dosyaları ekle
git add .

# Durumu kontrol et
git status
```

Beklenen output:
```
On branch master (master branch henüz oluşturulmadıysa main olabilir)
Changes to be committed:
  new file:   .gitignore
  new file:   Podfile
  new file:   README.md
  new file:   PROJECT_STRUCTURE.md
  new file:   COMPLETION_REPORT.md
  ...
```

### Adım 3: İlk Commit

```bash
git commit -m "Initial commit: BookTracker-iOS Swift project setup

- MVVM + Clean Architecture with SwiftUI
- 25 Swift files organized into 8 layers
- Firebase integration (Auth, Firestore, Storage)
- Google Books API integration
- Comprehensive documentation and setup guides"
```

### Adım 4: Remote Repository Ekle (GitHub)

**İlk olarak GitHub'da:**
1. GitHub'a giriş yap (github.com)
2. **New Repository** tıkla
3. Repository adı: `BookTracker-iOS`
4. Açıklama: "SwiftUI iOS implementation of BookTracker app"
5. Private/Public seç
6. **Create repository** tıkla
7. HTTPS veya SSH URL'ini kopyala

**Terminal'de:**
```bash
# Remote origin ekle
git remote add origin https://github.com/eneszabun/BookTracker-iOS.git
# veya SSH için:
git remote add origin git@github.com:eneszabun/BookTracker-iOS.git

# Doğrula
git remote -v
```

### Adım 5: Main Branch'e Push Et

```bash
# Eğer master'sa main'e rename et
git branch -M main

# Push et
git push -u origin main
```

---

## 🔧 Branch Strategy

### Main Branch (Production)
```bash
# Ana branch - sadece release-ready kod
```

### Develop Branch
```bash
# Features burada merge edilir
git checkout -b develop
git push -u origin develop
```

### Feature Branches
```bash
# Yeni özellik için
git checkout -b feature/authentication
# or
git checkout -b feature/book-search
# or
git checkout -b feature/profile-page

# Push et
git push -u origin feature/authentication

# Pull request açın GitHub'da
```

---

## 🔒 Güvenlik - Sensitive Files

⚠️ **KÜTÜRÜĞÜ:** Bu dosyaları `.gitignore`'a ekle ve commit'ten önce sil:

```bash
# .gitignore'da zaten var ama kontrol et:
GoogleService-Info.plist  # Firebase config
.env                      # Environment variables
.env.local               # Local configs
```

**Eğer sensitive file commit'lediysen:**
```bash
# Commit'ten kaldır
git rm --cached GoogleService-Info.plist
git commit --amend -m "Remove sensitive files"

# Dosyayı güvenliğe al
git ignore GoogleService-Info.plist
```

---

## 📝 Commit İçin İyi Uygulamalar

### Commit Message Format
```
<type>(<scope>): <subject>

<body>

<footer>
```

**Types:**
- `feat`: Yeni özellik
- `fix`: Bug fix
- `docs`: Dokümantasyon
- `style`: Code style (formatting, semicolons vb.)
- `refactor`: Refactoring
- `perf`: Performance improvement
- `test`: Test ekleme
- `chore`: Build config, dependencies vb.

**Örnekler:**
```bash
git commit -m "feat(auth): Add Google Sign-In integration"
git commit -m "fix(search): Fix empty query crash in book search"
git commit -m "docs: Update README with setup instructions"
git commit -m "refactor(models): Simplify BookClass structure"
```

---

## 🔄 Daily Workflow

```bash
# Son değişiklikleri al
git pull origin develop

# Yeni feature branch oluştur
git checkout -b feature/my-feature

# Kod yaz ve değişiklikleri stage et
git add .

# Commit et
git commit -m "feat(feature-name): Description"

# Push et
git push origin feature/my-feature

# GitHub'da Pull Request aç

# Review sonrası merge et
```

---

## 🚨 Sorun Giderme

### Commit'i Geri Al
```bash
# Son commit'i geri al (staged'e geri gönder)
git reset --soft HEAD~1

# Son commit'i tamamıyla sil (dikkat!)
git reset --hard HEAD~1
```

### Dosya Değişikliklerini Geri Al
```bash
# Belirli dosyayı geri al
git checkout -- path/to/file

# Tüm değişiklikleri geri al
git checkout -- .
```

### Remote ile Sync Olmayan Commit
```bash
# Force push (sadece kendi branch'inde!)
git push -f origin feature/my-branch

# Not: Main/develop branch'de force push yapma!
```

### Merge Conflict
```bash
# Conflict'leri gözle ve çöz
git status

# Çöz, sonra:
git add .
git commit -m "Resolve merge conflicts"
git push
```

---

## 📊 Kullanışlı Komutlar

```bash
# Commit geçmişi göster
git log --oneline

# Branch'i göster
git branch -a

# Değişiklikleri göster
git diff

# Staging alanını temizle
git reset

# Son push'a kadar temizle
git reset --hard origin/main

# Stash (geçici olarak kaydet)
git stash

# Stash'den geri al
git stash pop
```

---

## 🎯 Sonraki Aşamalar

1. ✅ Yerel proje kurulumu
2. ⬜ Git repository başlatma (yukarıdaki adımları takip et)
3. ⬜ Pod install ve Firebase setup
4. ⬜ API key'leri konfigüre et
5. ⬜ İlk test build (simulator)
6. ⬜ Feature development başlat

---

## 📚 Kaynaklar

- [Git Official Documentation](https://git-scm.com/doc)
- [GitHub Flow Guide](https://guides.github.com/introduction/flow/)
- [Semantic Commit Messages](https://www.conventionalcommits.org/)
- [Pro Git Book](https://git-scm.com/book/en/v2)

---

**Not:** Git setup'ından sonra aşağıdaki adımlar olacak:
- Pods entegrasyonu (`pod install`)
- Firebase config dosyalarını ekle
- Google API Keys configure et
- İlk build ve test

Sorularınız için bu dosyaya referans alabilirsiniz! 🚀
