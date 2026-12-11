# Google Cloud Deployment Guide

This guide will help you deploy the Fuel Buddy application to Google Cloud Platform.

## Prerequisites

1. **Google Cloud Account** - Create a free account at https://cloud.google.com
2. **Google Cloud SDK** - Install the gcloud CLI
3. **Firebase CLI** - Install for frontend deployment
4. **Docker** - For building backend containers
5. **MongoDB Atlas** - For cloud database (recommended)

## Step 1: Set Up Google Cloud Project

1. Go to [Google Cloud Console](https://console.cloud.google.com)
2. Create a new project or select existing one
3. Enable the following APIs:
   - Cloud Run API
   - Cloud Build API
   - Artifact Registry API

```bash
# Set your project
gcloud config set project YOUR_PROJECT_ID

# Enable APIs
gcloud services enable run.googleapis.com
gcloud services enable cloudbuild.googleapis.com
gcloud services enable artifactregistry.googleapis.com
```

## Step 2: Set Up MongoDB Atlas (Database)

1. Go to [MongoDB Atlas](https://www.mongodb.com/cloud/atlas)
2. Create a free cluster
3. Create a database user
4. Get your connection string (format: `mongodb+srv://user:password@cluster.mongodb.net/fuel-buddy`)
5. Whitelist IP addresses (0.0.0.0/0 for Cloud Run)

## Step 3: Configure Backend Environment Variables

Create a file `backend/.env.production`:

```env
PORT=5003
MONGODB_URI=mongodb+srv://YOUR_USER:YOUR_PASSWORD@YOUR_CLUSTER.mongodb.net/fuel-buddy
JWT_SECRET=your_secure_jwt_secret_here
JWT_EXPIRE=30d
```

## Step 4: Deploy Backend to Cloud Run

### Option A: Using Cloud Build (Recommended)

1. Set up Cloud Build triggers:

```bash
# Create a Docker repository
gcloud artifacts repositories create fuel-buddy-repo \
  --repository-format=docker \
  --location=us-central1

# Configure build triggers
gcloud builds submit --config cloudbuild.yaml .
```

2. Set environment variables in Cloud Build:

```bash
gcloud builds submit --config cloudbuild.yaml \
  --substitutions=_MONGODB_URI="your_mongodb_uri",_JWT_SECRET="your_jwt_secret",_JWT_EXPIRE="30d"
```

### Option B: Manual Deployment

```bash
# Build Docker image locally
cd backend
docker build -t fuel-buddy-backend .

# Tag for Google Cloud
docker tag fuel-buddy-backend gcr.io/YOUR_PROJECT_ID/fuel-buddy-backend

# Push to Google Container Registry
docker push gcr.io/YOUR_PROJECT_ID/fuel-buddy-backend

# Deploy to Cloud Run
gcloud run deploy fuel-buddy-backend \
  --image gcr.io/YOUR_PROJECT_ID/fuel-buddy-backend \
  --platform managed \
  --region us-central1 \
  --allow-unauthenticated \
  --port 5003 \
  --set-env-vars MONGODB_URI=your_mongodb_uri,JWT_SECRET=your_jwt_secret,JWT_EXPIRE=30d
```

3. Note the backend URL from the deployment output (e.g., `https://fuel-buddy-backend-xxxxx.a.run.app`)

## Step 5: Deploy Frontend to Firebase Hosting

1. Install Firebase CLI:

```bash
npm install -g firebase-tools
```

2. Login to Firebase:

```bash
firebase login
```

3. Initialize Firebase project:

```bash
firebase init
```

Select:
- Hosting
- Your project (or create new)

4. Update `.firebaserc` with your project ID:

```json
{
  "projects": {
    "default": "your-firebase-project-id"
  }
}
```

5. Build the frontend with production API URL:

```bash
cd frontend
# Create .env.production
echo "VITE_API_URL=https://your-backend-url.a.run.app/api" > .env.production

# Build
npm run build
```

6. Deploy to Firebase:

```bash
firebase deploy
```

## Step 6: Configure Firebase (Optional)

If you want to use Firebase Functions for backend instead:

1. Install Firebase Functions dependencies:

```bash
cd backend
npm install firebase-functions firebase-admin
```

2. Create `functions/index.js` for Firebase Functions

3. Deploy:

```bash
firebase deploy --only functions
```

## Step 7: Verify Deployment

1. **Backend**: Test the health endpoint
   ```bash
   curl https://your-backend-url.a.run.app/api
   ```

2. **Frontend**: Open your Firebase hosting URL
   - Format: `https://your-project-id.web.app`

## Step 8: Set Up CI/CD (Optional)

Create `.github/workflows/deploy.yml` for automated deployments:

```yaml
name: Deploy to Google Cloud

on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      
      - name: Deploy Backend
        uses: google-github-actions/deploy-cloud-run@v0
        with:
          service_name: fuel-buddy-backend
          image: gcr.io/${{ secrets.GCP_PROJECT_ID }}/fuel-buddy-backend
          region: us-central1
        env:
          MONGODB_URI: ${{ secrets.MONGODB_URI }}
          JWT_SECRET: ${{ secrets.JWT_SECRET }}
```

## Troubleshooting

### Backend Issues

- **Connection refused**: Check MongoDB Atlas IP whitelist
- **Build fails**: Verify Dockerfile and dependencies
- **Environment variables**: Ensure they're set in Cloud Run

### Frontend Issues

- **API calls failing**: Check CORS configuration in backend
- **Build errors**: Verify environment variables are set before build
- **Routing issues**: Ensure `firebase.json` has proper rewrites

## Cost Estimates

- **Cloud Run**: Free tier covers ~2 million requests/month
- **Firebase Hosting**: Free tier available
- **MongoDB Atlas**: Free tier (512MB storage)
- **Total**: Can be free for small applications

## Security Best Practices

1. Use strong JWT secrets
2. Enable HTTPS everywhere
3. Restrict MongoDB access with IP whitelisting
4. Use Google Cloud Secret Manager for sensitive data
5. Enable Cloud Armor for DDoS protection

## Monitoring

- **Cloud Run**: View logs in Google Cloud Console
- **Firebase**: Use Firebase Console for hosting analytics
- **MongoDB**: Monitor via Atlas dashboard
