from __future__ import annotations

from fastapi import APIRouter

from app.api.v2.applications import router as applications_router
from app.api.v2.assessments import router as assessments_router
from app.api.v2.auth import router as auth_router
from app.api.v2.catalog import router as catalog_router
from app.api.v2.crop_cycles import router as crop_cycles_router
from app.api.v2.education import router as education_router
from app.api.v2.fields import router as fields_router
from app.api.v2.health import router as health_router
from app.api.v2.scouting import router as scouting_router
from app.api.v2.stewardship import router as stewardship_router

api_router = APIRouter()
api_router.include_router(health_router)
api_router.include_router(auth_router)
api_router.include_router(catalog_router)
api_router.include_router(fields_router)
api_router.include_router(crop_cycles_router)
api_router.include_router(scouting_router)
api_router.include_router(stewardship_router)
api_router.include_router(education_router)
api_router.include_router(assessments_router)
api_router.include_router(applications_router)
