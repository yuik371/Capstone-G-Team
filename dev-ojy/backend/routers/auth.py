import os
import re
import httpx
import xml.etree.ElementTree as ET
from datetime import datetime, timedelta, timezone
import traceback

from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

import jwt
from fastapi import APIRouter, HTTPException, status, Depends, Query, Request
from pwdlib import PasswordHash
from bson import ObjectId


from models.user import LoginRequest, RegisterRequest, TokenResponse, HospitalLinkRequestCreate, AccountRequestCreate, AllowedIPRequest
from services.auth_service import add_allowed_ip, get_current_user, get_me, execute_register, execute_login, create_account_request

router = APIRouter()

ER_API_KEY = os.getenv("ER_API_KEY")
JWT_SECRET_KEY = os.getenv("JWT_SECRET_KEY")
JWT_ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 2400


#병원 이름 == hpid 반환
@router.get("/link/hospitals" , summary="병원 hpid 반환")
async def link_hospitals(name: str = Query(min_length=2,max_length=100), current_user=Depends(get_current_user)):
    url = ("https://apis.data.go.kr/B552657/ErmctInfoInqireService/getEmrrmRltmUsefulSckbdInfoInqire")
    try:
        
        async with httpx.AsyncClient(timeout=15) as client:
            response = await client.get(url,
                                        params={
                                            "serviceKey": ER_API_KEY,
                                            "pageNo": 1,
                                            "numOfRows": 1000
                                        })

            response.raise_for_status()
    except httpx.HTTPError as exc:
        print(f"공공데이터 API 호출 실패: {type(exc).__name__}: {exc!r}")
        raise HTTPException(status_code=502, detail="공공데이터 API 연결 실패") from exc

    except httpx.RequestError as exc:
        print("공공데이터 연결 오류:", repr(exc))
        raise HTTPException(status_code=502, detail="병원 조회 실패") from exc



    def normalize(value: str):
        return re.sub(r"\s+","",value).casefold()

    search_name = normalize(name)
    exact_matches = []
    similar_matches = []
    root = ET.fromstring(response.text)

    for item in root.iter("item"):
        hospital_name = item.findtext("dutyName")
        hpid = item.findtext("hpid")

        if not hospital_name or not hpid:
            continue

        normalized_hospital_name = normalize(hospital_name)
        hospital = {
            "name": hospital_name,
            "hpid": hpid,
            "address": item.findtext("dutyAddr"),
        }

        if normalized_hospital_name == search_name:
            exact_matches.append(hospital)
        elif search_name in normalized_hospital_name:
            similar_matches.append(hospital)

    print("검색병원명:", name)
    return {
        "exact_matches": exact_matches,
        "similar_matches": similar_matches[:10],
    }


#역할 추출
@router.get("/me", summary="역할 및 아이디 반환")
async def me(user=Depends(get_current_user)):
    return await get_me(user)

#회원가입
@router.post("/register", status_code=status.HTTP_201_CREATED, summary="회원가입")
async def register(user: RegisterRequest):
    return await execute_register(user)
    


@router.post("/login", response_model=TokenResponse, summary="로그인")
async def login(credentials: LoginRequest, request: Request):
    return await execute_login(credentials,request)


#병원 계정 발급 요청
@router.post("/link/requests",  status_code=status.HTTP_201_CREATED, summary="계정 발급 요청")
async def account_request(request: AccountRequestCreate, current_user=Depends(get_current_user)):
    return await create_account_request(request,current_user)

@router.post("/allowed-ip")
async def allowed_ip(body: AllowedIPRequest, user=Depends(get_current_user)):
    return await add_allowed_ip(body,user)