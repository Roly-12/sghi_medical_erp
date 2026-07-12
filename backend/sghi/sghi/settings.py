from pathlib import Path
import base64
import hashlib
import os

from cryptography.fernet import Fernet
from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(BASE_DIR.parent / '.env')

# 🔐 SÉCURITÉ: SECRET_KEY doit être définie en production
_secret_key = os.getenv('SECRET_KEY')
if not _secret_key:
    if os.getenv('DEBUG', 'True').lower() in ('1', 'true', 'yes'):
        # Dev only - auto-generate
        _secret_key = 'dev-insecure-change-in-production-' + os.urandom(32).hex()[:32]
    else:
        raise ValueError('SECRET_KEY doit être défini en production via .env')
SECRET_KEY = _secret_key

# 🔐 DEBUG doit être False en production
DEBUG = os.getenv('DEBUG', 'False').lower() in ('1', 'true', 'yes')

# 🔐 ALLOWED_HOSTS stricte en production
_default_hosts = 'localhost,127.0.0.1' if DEBUG else 'example.com'
ALLOWED_HOSTS = [h.strip() for h in os.getenv('ALLOWED_HOSTS', _default_hosts).split(',')]

INSTALLED_APPS = [
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
    'corsheaders',
    'clinical',
    'laboratory',
    'pharmacy',
    'billing',
    'rh',
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'whitenoise.middleware.WhiteNoiseMiddleware',
    'corsheaders.middleware.CorsMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'sghi.metrics_middleware.PrometheusMetricsMiddleware',
    'sghi.middleware.AuditMiddleware',
    'sghi.rate_limit_middleware.RateLimitMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'sghi.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [BASE_DIR / 'templates'],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'sghi.wsgi.application'

DB_ENGINE = os.getenv('DB_ENGINE', 'postgresql')
_database_url = os.getenv('DATABASE_URL', '').strip()
if _database_url:
    import dj_database_url

    DATABASES = {
        'default': dj_database_url.parse(
            _database_url,
            conn_max_age=600,
            ssl_require=not DEBUG,
        )
    }
elif DB_ENGINE == 'sqlite':
    DATABASES = {
        'default': {
            'ENGINE': 'django.db.backends.sqlite3',
            'NAME': BASE_DIR / 'db.sqlite3',
        }
    }
else:
    DATABASES = {
        'default': {
            'ENGINE': 'django.db.backends.postgresql',
            'NAME': os.getenv('DB_NAME', 'sghi_db'),
            'USER': os.getenv('DB_USER', 'postgres'),
            'PASSWORD': os.getenv('DB_PASSWORD', ''),
            'HOST': os.getenv('DB_HOST', 'localhost'),
            'PORT': os.getenv('DB_PORT', '5432'),
        }
    }

AUTH_PASSWORD_VALIDATORS = [
    {'NAME': 'django.contrib.auth.password_validation.UserAttributeSimilarityValidator'},
    {'NAME': 'django.contrib.auth.password_validation.MinimumLengthValidator'},
    {'NAME': 'django.contrib.auth.password_validation.CommonPasswordValidator'},
    {'NAME': 'django.contrib.auth.password_validation.NumericPasswordValidator'},
]

LANGUAGE_CODE = 'fr-fr'
TIME_ZONE = 'Africa/Brazzaville'
USE_I18N = True
USE_TZ = True

# 🔐 Sécurité HTTP headers
if not DEBUG:
    SECURE_SSL_REDIRECT = True
    SESSION_COOKIE_SECURE = True
    CSRF_COOKIE_SECURE = True
    CSRF_COOKIE_HTTPONLY = True
    SECURE_HSTS_SECONDS = 31536000
    SECURE_HSTS_INCLUDE_SUBDOMAINS = True
    SECURE_HSTS_PRELOAD = True

STATIC_URL = 'static/'
STATIC_ROOT = BASE_DIR / 'staticfiles'
STORAGES = {
    'default': {
        'BACKEND': 'django.core.files.storage.FileSystemStorage',
    },
    'staticfiles': {
        'BACKEND': 'whitenoise.storage.CompressedStaticFilesStorage',
    },
}
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

FRONTEND_URL = os.getenv('FRONTEND_URL', 'http://localhost:5173').rstrip('/')
MOBILE_URL = os.getenv('MOBILE_URL', '').rstrip('/')
PUBLIC_BASE_URL = os.getenv('PUBLIC_BASE_URL', 'http://127.0.0.1:8000').rstrip('/')
_render_url = os.getenv('RENDER_EXTERNAL_URL', '').rstrip('/')
if _render_url and PUBLIC_BASE_URL in ('http://127.0.0.1:8000', ''):
    PUBLIC_BASE_URL = _render_url

CORS_ALLOW_ALL_ORIGINS = False  # 🔐 TOUJOURS False en production
if DEBUG:
    CORS_ALLOWED_ORIGINS = [
        'http://localhost:5173',
        'http://127.0.0.1:5173',
        'http://localhost:8080',
        'http://127.0.0.1:8080',
    ]
    # Flutter web (port aléatoire) + autres outils locaux
    CORS_ALLOWED_ORIGIN_REGEXES = [
        r'^http://localhost:\d+$',
        r'^http://127\.0\.0\.1:\d+$',
    ]
else:
    # Production: lister explicitement les origines autorisées
    _cors = os.getenv('CORS_ALLOWED_ORIGINS', '').strip()
    CORS_ALLOWED_ORIGINS = [o.strip() for o in _cors.split(',') if o.strip()] if _cors else []
    _mobile_url = MOBILE_URL
    for _origin in (FRONTEND_URL, _mobile_url):
        if _origin and _origin not in CORS_ALLOWED_ORIGINS:
            CORS_ALLOWED_ORIGINS.append(_origin)
    # Previews et prod Vercel (sghi-medical-erp.vercel.app, sghi-medical-xxx.vercel.app)
    CORS_ALLOWED_ORIGIN_REGEXES = [
        r'^https://([a-z0-9-]+\.)*vercel\.app$',
    ]
CORS_ALLOW_CREDENTIALS = True

MEDIA_URL = '/media/'
MEDIA_ROOT = os.path.join(BASE_DIR, 'media')

def _normalize_fernet_key(value: str) -> str:
    """Accepte une clé Fernet native ou dérive une clé valide depuis un secret arbitraire."""
    try:
        Fernet(value.encode())
        return value
    except ValueError:
        derived = base64.urlsafe_b64encode(hashlib.sha256(value.encode()).digest()).decode()
        return derived


_fernet_env = os.getenv('FERNET_KEY', '')
if _fernet_env:
    FERNET_KEY = _normalize_fernet_key(_fernet_env)
else:
    _key_file = BASE_DIR / '.fernet_key'
    if _key_file.exists():
        FERNET_KEY = _key_file.read_text().strip()
    else:
        FERNET_KEY = Fernet.generate_key().decode()
        _key_file.write_text(FERNET_KEY)

DEFAULT_FROM_EMAIL = os.getenv('DEFAULT_FROM_EMAIL', 'noreply@sghi-medical.com')
EMAIL_BACKEND = 'django.core.mail.backends.smtp.EmailBackend'
EMAIL_HOST = os.getenv('EMAIL_HOST', 'smtp.gmail.com')
EMAIL_PORT = int(os.getenv('EMAIL_PORT', '587'))
EMAIL_USE_TLS = True
EMAIL_HOST_USER = os.getenv('EMAIL_HOST_USER', '')
EMAIL_HOST_PASSWORD = os.getenv('EMAIL_HOST_PASSWORD', '')
EMAIL_TIMEOUT = int(os.getenv('EMAIL_TIMEOUT', '15'))

# Brevo (Sendinblue) — API HTTPS, fonctionne sur Render Free (SMTP port 587 bloqué)
BREVO_API_KEY = os.getenv('BREVO_API_KEY', '')
BREVO_SENDER_EMAIL = os.getenv('BREVO_SENDER_EMAIL', '')

LOGIN_URL = '/login/'
LOGIN_REDIRECT_URL = '/dashboard/'
LOGOUT_REDIRECT_URL = '/login/'

# 🔐 Logging pour audit et debugging
LOGGING = {
    'version': 1,
    'disable_existing_loggers': False,
    'formatters': {
        'verbose': {
            'format': '{levelname} {asctime} {module} {process:d} {thread:d} {message}',
            'style': '{',
        },
    },
    'handlers': {
        'console': {
            'class': 'logging.StreamHandler',
            'formatter': 'verbose',
        },
        'file': {
            'class': 'logging.handlers.RotatingFileHandler',
            'filename': BASE_DIR / 'logs' / 'django.log',
            'maxBytes': 10485760,  # 10MB
            'backupCount': 5,
            'formatter': 'verbose',
        },
    },
    'loggers': {
        'django': {
            'handlers': ['console', 'file'] if not DEBUG else ['console'],
            'level': 'INFO',
            'propagate': False,
        },
        'sghi': {
            'handlers': ['console', 'file'] if not DEBUG else ['console'],
            'level': 'DEBUG' if DEBUG else 'INFO',
            'propagate': False,
        },
    },
}
# Créer le répertoire logs s'il n'existe pas
(BASE_DIR / 'logs').mkdir(exist_ok=True)

_redis_url = os.getenv('REDIS_URL', '').strip()
if _redis_url:
    CACHES = {
        'default': {
            'BACKEND': 'django_redis.cache.RedisCache',
            'LOCATION': _redis_url,
            'OPTIONS': {
                'CLIENT_CLASS': 'django_redis.client.DefaultClient',
                'CONNECTION_POOL_KWARGS': {'max_connections': 50},
            },
            'KEY_PREFIX': 'sghi',
        }
    }
else:
    CACHES = {
        'default': {
            'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
        }
    }

DASHBOARD_CACHE_SECONDS = int(os.getenv('DASHBOARD_CACHE_SECONDS', '60'))

# Anti brute-force (voir sghi.brute_force_protection)
BRUTE_FORCE_LOGIN_MAX_FAILURES = int(os.getenv('BRUTE_FORCE_LOGIN_MAX_FAILURES', '5'))
BRUTE_FORCE_LOGIN_LOCKOUT = int(os.getenv('BRUTE_FORCE_LOGIN_LOCKOUT', '1800'))
BRUTE_FORCE_MFA_MAX_FAILURES = int(os.getenv('BRUTE_FORCE_MFA_MAX_FAILURES', '5'))
BRUTE_FORCE_MFA_LOCKOUT = int(os.getenv('BRUTE_FORCE_MFA_LOCKOUT', '900'))

if _redis_url:
    CELERY_BROKER_URL = _redis_url
    CELERY_RESULT_BACKEND = _redis_url
    CELERY_ACCEPT_CONTENT = ['json']
    CELERY_TASK_SERIALIZER = 'json'
    CELERY_RESULT_SERIALIZER = 'json'
    CELERY_BEAT_SCHEDULE = {
        'refresh-dashboard-cache': {
            'task': 'clinical.refresh_dashboard_cache',
            'schedule': float(DASHBOARD_CACHE_SECONDS),
        },
    }

# Cookies CSRF pour le SPA Vue
CSRF_COOKIE_HTTPONLY = False
CSRF_COOKIE_SAMESITE = 'Lax'

_default_csrf_origins = os.getenv('CSRF_TRUSTED_ORIGINS', 'http://localhost:5173,http://127.0.0.1:5173').strip()
CSRF_TRUSTED_ORIGINS = [origin.strip() for origin in _default_csrf_origins.split(',') if origin.strip()]
for _origin in (FRONTEND_URL, MOBILE_URL, PUBLIC_BASE_URL, _render_url):
    if _origin:
        CSRF_TRUSTED_ORIGINS.append(_origin)
CSRF_TRUSTED_ORIGINS = list(dict.fromkeys(CSRF_TRUSTED_ORIGINS))

JWT_ACCESS_HOURS = int(os.getenv('JWT_ACCESS_HOURS', '1'))
JWT_REFRESH_DAYS = int(os.getenv('JWT_REFRESH_DAYS', '7'))

# Sécurité production (CdC §2 / §5)
if not DEBUG:
    SECURE_SSL_REDIRECT = os.getenv('SECURE_SSL_REDIRECT', 'True').lower() in ('1', 'true', 'yes')
    SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')
    SESSION_COOKIE_SECURE = True
    CSRF_COOKIE_SECURE = True
    SECURE_HSTS_SECONDS = int(os.getenv('SECURE_HSTS_SECONDS', '31536000'))
    SECURE_HSTS_INCLUDE_SUBDOMAINS = True
    SECURE_CONTENT_TYPE_NOSNIFF = True
    SECURE_BROWSER_XSS_FILTER = True
    X_FRAME_OPTIONS = 'DENY'
    CORS_ALLOW_ALL_ORIGINS = False
    _extra_origins = os.getenv('CORS_ALLOWED_ORIGINS', '')
    if _extra_origins:
        for _origin in _extra_origins.split(','):
            _origin = _origin.strip()
            if _origin and _origin not in CORS_ALLOWED_ORIGINS:
                CORS_ALLOWED_ORIGINS.append(_origin)

# Logs JSON pour ELK / Logstash (champ service pour indexation)
LOGGING = {
    'version': 1,
    'disable_existing_loggers': False,
    'formatters': {
        'json': {
            'format': '{"level":"%(levelname)s","time":"%(asctime)s","logger":"%(name)s","message":"%(message)s","service":"sghi-api"}',
        },
    },
    'handlers': {
        'console': {
            'class': 'logging.StreamHandler',
            'formatter': 'json',
        },
    },
    'root': {
        'handlers': ['console'],
        'level': os.getenv('LOG_LEVEL', 'INFO'),
    },
}

# Chiffrement fichiers sensibles au repos (AES-256 via Fernet)
FILE_ENCRYPTION_AT_REST = os.getenv('FILE_ENCRYPTION_AT_REST', 'true').lower() in ('1', 'true', 'yes')
CLAMAV_HOST = os.getenv('CLAMAV_HOST', '')

# ========== JWT SECURITY ==========
JWT_SECRET = os.getenv('JWT_SECRET', SECRET_KEY)
JWT_ALGORITHM = 'HS256'
JWT_ACCESS_TOKEN_LIFETIME = 3600  # 1 heure
JWT_REFRESH_TOKEN_LIFETIME = 86400 * 7  # 7 jours