from fastapi import FastAPI,Depends
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
from routers import auth, hospital,admin, amb
from contextlib import asynccontextmanager
from db.mongo import link_edge_map_collection, traffic_info_collection, incident_info_collection

from services.traffic_service import execute_incident_snapshot, execute_traffic_snapshot
from services.er_service import hospital_all_update
from services.amb_service import apply_realtime, G, apply_incident
from cache.traffic_cache import link_to_edge , incident_cache
import asyncio
from functools import partial

BOUNDS = {"min_x": 127.20, "max_x": 128.70, "min_y": 35.95, "max_y": 37.30}
SNAP_LABEL = "chungbuk"


async def run_periodically(func, interval, name):
    while True:
        try:
            await func()
        except Exception as e:
            print(f"{name} 갱신 실패:", e)
        await asyncio.sleep(interval)

async def apply_latest_traffic():
    snap = await traffic_info_collection.find_one(sort=[("collectedAt", -1)])
    if not snap:
        return
    applied = await asyncio.to_thread(apply_realtime, G, link_to_edge, snap["items"])
    print("반영된 간선 수:", applied)

async def apply_latest_incidents():
    inc = await incident_info_collection.find_one(sort=[("collectedAt", -1)])
    items = []
    if inc:
        for it in inc["items"]:
            try:
                items.append({**it, "lat": float(it["coordY"]), "lon": float(it["coordX"])})
            except (ValueError, KeyError):
                continue
    incident_cache["items"] = items
    incident_cache["updatedAt"] = inc["collectedAt"].isoformat() if inc else None
    applied = await asyncio.to_thread(apply_incident, G, link_to_edge, items)
    print("사고 페널티 적용 간선:", applied)

async def refresh_traffic():
    await execute_traffic_snapshot(SNAP_LABEL, BOUNDS)   
    await apply_latest_traffic()                         

async def refresh_incidents():
    await execute_incident_snapshot(SNAP_LABEL, BOUNDS)
    await apply_latest_incidents()

@asynccontextmanager
async def lifespan(app: FastAPI):
    rows = await link_edge_map_collection.find().to_list(None)
    link_to_edge.update({r["linkId"]: (r["u"], r["v"], r["key"]) for r in rows})
    print("링크 매핑 로드:", len(link_to_edge))

    await apply_latest_incidents()
    await apply_latest_traffic()

    tasks = [
        asyncio.create_task(run_periodically(hospital_all_update, 300, "병원")),
        #API 호출 횟수제한으로 인해 막아둠
        #asyncio.create_task(run_periodically(refresh_traffic, 600, "소통")),
        #asyncio.create_task(run_periodically(refresh_incidents, 600, "돌발")),
    ]
    yield
    for t in tasks:
        t.cancel()



app = FastAPI(title="응급실 관제 시스템", lifespan=lifespan)

app.include_router(auth.router, prefix="/auth", tags=["Auth"])
app.include_router(hospital.router, prefix="/hospital", tags=["Hospital"], dependencies=[Depends(auth.get_current_user)])
app.include_router(admin.router, prefix="/admin", tags=["Admin"], dependencies=[Depends(auth.get_current_user)])
app.include_router(amb.router, prefix="/amb", tags=["Amb"], dependencies=[Depends(auth.get_current_user)])

app.add_middleware(CORSMiddleware, allow_origins=["http://localhost:5173","http://localhost:8000", "https://er-capstone-g.onrender.com"],
                   allow_credentials=True, allow_methods=["GET","POST","PUT","PATCH","DELETE","OPTIONS"], allow_headers=["*"])