"""Interopérabilité HL7 v2 (stub HTTP — CdC §6). Parsing ADT / ORU minimal."""
import re
from typing import Optional

from ninja import Router, Schema

router = Router(tags=['HL7'])


class HL7MessageIn(Schema):
    message: str


def _parse_segments(raw: str) -> dict:
    segments = {}
    for line in raw.replace('\r', '\n').split('\n'):
        line = line.strip()
        if not line or '|' not in line:
            continue
        parts = line.split('|')
        seg_type = parts[0]
        segments.setdefault(seg_type, []).append(parts)
    return segments


def _detect_type(msh: list) -> str:
    if len(msh) < 9:
        return 'UNKNOWN'
    return msh[8] if len(msh) > 8 else 'UNKNOWN'


@router.get('/capabilities', auth=None)
def hl7_capabilities(request):
    return {
        'standard': 'HL7 v2.5',
        'transport': ['HTTP POST /api/hl7/message'],
        'supported_messages': [
            'ADT^A01 — admission patient',
            'ADT^A03 — sortie patient',
            'ORU^R01 — résultat laboratoire',
        ],
        'encoding': 'UTF-8',
        'facility': 'SGHI Brazzaville',
    }


@router.post('/message')
def parse_hl7_message(request, payload: HL7MessageIn):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body

    segments = _parse_segments(payload.message)
    msh_list = segments.get('MSH', [[]])[0]
    msg_type = _detect_type(msh_list)

    patient_id = None
    patient_name = None
    if 'PID' in segments:
        pid = segments['PID'][0]
        if len(pid) > 3:
            patient_id = pid[3] or None
        if len(pid) > 5:
            patient_name = pid[5].replace('^', ' ').strip() or None

    observation = None
    if 'OBX' in segments:
        obx = segments['OBX'][0]
        if len(obx) > 5:
            observation = obx[5]

    result = {
        'success': True,
        'messageType': msg_type,
        'segments': list(segments.keys()),
        'patientIdentifier': patient_id,
        'patientName': patient_name,
        'observationValue': observation,
        'ack': f'MSA|AA|{msh_list[9] if len(msh_list) > 9 else "1"}',
    }

    if msg_type.startswith('ADT^A01'):
        result['action'] = 'admit'
    elif msg_type.startswith('ADT^A03'):
        result['action'] = 'discharge'
    elif msg_type.startswith('ORU^R01'):
        result['action'] = 'lab_result'
    else:
        result['action'] = 'unknown'

    return result

