# Google Cloud Deployment Script for Fuel Buddy
# This script helps deploy the application to Google Cloud Platform

Write-Host "=== Fuel Buddy Google Cloud Deployment ===" -ForegroundColor Cyan
Write-Host ""

# Check prerequisites
Write-Host "Checking prerequisites..." -ForegroundColor Yellow

# Check if gcloud is installed
$gcloudInstalled = Get-Command gcloud -ErrorAction SilentlyContinue
if (-not $gcloudInstalled) {
    Write-Host "ERROR: Google Cloud SDK (gcloud) is not installed." -ForegroundColor Red
    Write-Host "Download from: https://cloud.google.com/sdk/docs/install" -ForegroundColor Yellow
    exit 1
}

# Check if Docker is installed
$dockerInstalled = Get-Command docker -ErrorAction SilentlyContinue
if (-not $dockerInstalled) {
    Write-Host "ERROR: Docker is not installed." -ForegroundColor Red
    Write-Host "Download from: https://www.docker.com/products/docker-desktop" -ForegroundColor Yellow
    exit 1
}

# Check if Firebase CLI is installed
$firebaseInstalled = Get-Command firebase -ErrorAction SilentlyContinue
if (-not $firebaseInstalled) {
    Write-Host "WARNING: Firebase CLI is not installed. Installing..." -ForegroundColor Yellow
    npm install -g firebase-tools
}

Write-Host "All prerequisites installed!" -ForegroundColor Green
Write-Host ""

# Get Google Cloud Project ID
$projectId = Read-Host "Enter your Google Cloud Project ID"
if ([string]::IsNullOrWhiteSpace($projectId)) {
    Write-Host "ERROR: Project ID is required" -ForegroundColor Red
    exit 1
}

# Set gcloud project
Write-Host "Setting Google Cloud project..." -ForegroundColor Yellow
gcloud config set project $projectId

# Enable required APIs
Write-Host "Enabling required APIs..." -ForegroundColor Yellow
gcloud services enable run.googleapis.com
gcloud services enable cloudbuild.googleapis.com
gcloud services enable artifactregistry.googleapis.com

Write-Host "APIs enabled successfully!" -ForegroundColor Green
Write-Host ""

# Get MongoDB URI
$mongodbUri = Read-Host "Enter your MongoDB Atlas connection string (mongodb+srv://...)"
if ([string]::IsNullOrWhiteSpace($mongodbUri)) {
    Write-Host "ERROR: MongoDB URI is required" -ForegroundColor Red
    exit 1
}

# Get JWT Secret
$jwtSecret = Read-Host "Enter your JWT secret (or press Enter to generate one)"
if ([string]::IsNullOrWhiteSpace($jwtSecret)) {
    $jwtSecret = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 32 | % {[char]$_})
    Write-Host "Generated JWT Secret: $jwtSecret" -ForegroundColor Green
}

# Create backend .env.production
Write-Host "Creating backend environment configuration..." -ForegroundColor Yellow
$envContent = @"
PORT=5003
MONGODB_URI=$mongodbUri
JWT_SECRET=$jwtSecret
JWT_EXPIRE=30d
"@
$envContent | Out-File -FilePath "backend/.env.production" -Encoding UTF8
Write-Host "Backend environment configured!" -ForegroundColor Green
Write-Host ""

# Deploy Backend
Write-Host "=== Deploying Backend to Cloud Run ===" -ForegroundColor Cyan
$deployBackend = Read-Host "Deploy backend now? (y/n)"
if ($deployBackend -eq 'y') {
    Write-Host "Building Docker image..." -ForegroundColor Yellow
    cd backend
    docker build -t fuel-buddy-backend .
    
    Write-Host "Tagging image for Google Cloud..." -ForegroundColor Yellow
    docker tag fuel-buddy-backend gcr.io/$projectId/fuel-buddy-backend
    
    Write-Host "Pushing to Google Container Registry..." -ForegroundColor Yellow
    docker push gcr.io/$projectId/fuel-buddy-backend
    
    Write-Host "Deploying to Cloud Run..." -ForegroundColor Yellow
    $backendUrl = gcloud run deploy fuel-buddy-backend `
        --image gcr.io/$projectId/fuel-buddy-backend `
        --platform managed `
        --region us-central1 `
        --allow-unauthenticated `
        --port 5003 `
        --set-env-vars MONGODB_URI=$mongodbUri,JWT_SECRET=$jwtSecret,JWT_EXPIRE=30d
    
    cd ..
    
    # Extract URL from output
    if ($backendUrl -match 'https://[a-zA-Z0-9\-]+\.a\.run\.app') {
        $backendApiUrl = $matches[0] + "/api"
        Write-Host "Backend deployed to: $backendApiUrl" -ForegroundColor Green
    }
} else {
    $backendApiUrl = Read-Host "Enter your backend API URL (e.g., https://xxx.a.run.app/api)"
}

Write-Host ""

# Deploy Frontend
Write-Host "=== Deploying Frontend to Firebase ===" -ForegroundColor Cyan
$deployFrontend = Read-Host "Deploy frontend now? (y/n)"
if ($deployFrontend -eq 'y') {
    # Login to Firebase
    Write-Host "Logging into Firebase..." -ForegroundColor Yellow
    firebase login
    
    # Initialize Firebase if needed
    if (-not (Test-Path ".firebaserc")) {
        Write-Host "Initializing Firebase project..." -ForegroundColor Yellow
        firebase init
    }
    
    # Update .firebaserc with project ID
    $firebaseConfig = @{
        projects = @{
            default = $projectId
        }
    }
    $firebaseConfig | ConvertTo-Json -Depth 10 | Out-File -FilePath ".firebaserc" -Encoding UTF8
    
    # Build frontend with production API URL
    Write-Host "Building frontend..." -ForegroundColor Yellow
    cd frontend
    $envContent = "VITE_API_URL=$backendApiUrl"
    $envContent | Out-File -FilePath ".env.production" -Encoding UTF8
    npm run build
    cd ..
    
    # Deploy to Firebase
    Write-Host "Deploying to Firebase Hosting..." -ForegroundColor Yellow
    firebase deploy
    
    Write-Host "Frontend deployed successfully!" -ForegroundColor Green
}

Write-Host ""
Write-Host "=== Deployment Complete ===" -ForegroundColor Green
Write-Host "Backend URL: $backendApiUrl" -ForegroundColor Cyan
Write-Host "Frontend URL: https://$projectId.web.app" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "1. Test your backend API at $backendApiUrl" -ForegroundColor White
Write-Host "2. Open your frontend at https://$projectId.web.app" -ForegroundColor White
Write-Host "3. Check Google Cloud Console for logs and monitoring" -ForegroundColor White
