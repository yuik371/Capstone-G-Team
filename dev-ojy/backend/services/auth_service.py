from fastapi import HTTPException
import os

from datetime import datetime, timedelta, timezone
import jwt
from db.mongo import users_collection,account_request_collection
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from fastapi import APIRouter, HTTPException, status, Depends, Query, Request
from pwdlib import PasswordHash
from bson import ObjectId

bearer_scheme = HTTPBearer()
password_hash = PasswordHash.recommended()

ER_API_KEY = os.getenv("ER_API_KEY")
JWT_SECRET_KEY = os.getenv("JWT_SECRET_KEY")
JWT_ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 2400


#JWT 생성
def create_access_token(user_id: str):
    if not JWT_SECRET_KEY:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="환경 변수 없음")

    expires_at = datetime.now(timezone.utc) + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    payload = {"sub": user_id, "exp": expires_at}
    return jwt.encode(payload, JWT_SECRET_KEY, algorithm=JWT_ALGORITHM)

#JWT 사용
async def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme),):
    try:
        payload = jwt.decode(credentials.credentials, JWT_SECRET_KEY, algorithms=[JWT_ALGORITHM])
        user_id = payload.get("sub")
        if not user_id:
            raise HTTPException(status_code=401, detail="user_id 없음")
        user = await users_collection.find_one({"_id": ObjectId(user_id)})
        if not user:
            raise HTTPException(status_code=401, detail="user 없음")
        return user
    except jwt.PyJWTError:
        raise HTTPException(status_code=401, detail="토큰 오류")


async def add_allowed_ip(body, user):
    ip_str = str(body.ip)

    userid = user.get("userid")
    if userid is None:
        raise HTTPException(status_code=401, detail="사용자 정보를 확인할 수 없습니다.")

    result = await users_collection.update_one({"userid": userid},{
        "$addToSet": {"allowed_ip": ip_str}
    })

    if result.matched_count == 0:
        raise HTTPException(status_code=401, detail="사용자 정보를 확인할 수 없습니다.")

    return {"message" : "허용 IP를 추가했습니다.", "ip": ip_str}

async def get_me(user):
    return {"role": user.get("role"), "userid": user.get("userid")}

async def execute_register(user):
    userid = user.userid.strip()
    if await users_collection.find_one({"userid": userid}):
        raise HTTPException(
            status_code=409, detail="이미 가입된 계정입니다.")

    document = {
        "userid": user.userid.strip(),
        "hospitalid": None,
        "ambid": None,
        "password_hash": password_hash.hash(user.password),
        "role": "user",
        "hospitalid": None,
        "created_at": datetime.now(timezone(timedelta(hours=9))),
    }
    
    try:
        result = await users_collection.insert_one(document)
    except Exception as exc:
        # email unique index가 이미 있다면 동시 가입 중복도 안전하게 처리한다.
        if getattr(exc, "code", None) == 11000:
            raise HTTPException(
                status_code=409, detail="이미 가입된 계정입니다.") from exc
        raise

    return {"message": "회원가입이 완료되었습니다.", "user_id": str(result.inserted_id)}

async def execute_login(credentials, request):
    userid = credentials.userid.strip()
    user = await users_collection.find_one({"userid": userid})

    if not user or not password_hash.verify(
        credentials.password, user.get("password_hash", "")
    ):
        raise HTTPException(
            status_code=401,detail="계정 또는 비밀번호가 올바르지 않습니다.",headers={"WWW-Authenticate": "Bearer"})
    return {
        "access_token": create_access_token(str(user["_id"])),
        "message": f"로그인 완료 {userid}님"
    }

async def create_account_request(request,current_user):
    userid = str(current_user["_id"])

    existing = await account_request_collection.find_one({
        "userid": userid,
        "account_type": request.account_type,
        "status": "pending",
    })

    if existing:
        raise HTTPException(status_code=409, detail="같은 종류의 계정 연결이 이미 존재합니다.")

    document = request.model_dump()
    document.update({
        "userid": userid,
        "status": "pending",
        "created_at": datetime.now(timezone(timedelta(hours=9)))
    })

    result = await account_request_collection.insert_one(document)

    return{
        "message": "계정 연결 신청을 완료하였습니다."
    }
