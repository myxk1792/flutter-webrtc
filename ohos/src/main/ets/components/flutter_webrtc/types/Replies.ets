export class CreateVideoRendererReply {
    textureId: number = 0;
    constructor(textureId: number) {
        this.textureId = textureId;
    }
}
export class SourcesReply {
    sources: Array<Object> = [];
}
export class TextureEventReply {
    event: string = '';
    id: number = 0;
    width: number = 0;
    height: number = 0;
    constructor(event: string, textureId: number, width: number, height: number) {
        this.event = event;
        this.id = textureId;
        this.width = width;
        this.height = height;
    }
}
export class PeerConnectionReply {
    peerConnectionId: string = '';
    constructor(peerConnectionId: string) {
        this.peerConnectionId = peerConnectionId;
    }
}
export class StateReply {
    state: string = '';
    constructor(state: string) {
        this.state = state;
    }
}
export class DataChannelReply {
    id: number = -1;
    label: string = '';
    flutterId: string = '';
    constructor(id: number, label: string, flutterId: string) {
        this.id = id;
        this.label = label;
        this.flutterId = flutterId;
    }
}
export class TrackReply {
    id: string = '';
    label: string = '';
    kind: string = '';
    enabled: boolean = false;
    readyState: string = '';
    remote: boolean = false;
    constructor(id: string, label: string, kind: string, enabled: boolean, readyState: string, remote: boolean) {
        this.id = id;
        this.label = label;
        this.kind = kind;
        this.enabled = enabled;
        this.readyState = readyState;
        this.remote = remote;
    }
}
export class StreamReply {
    streamId: string = '';
    id: string = '';
    ownerTag: string = '';
    audioTracks: Array<Object> = [];
    videoTracks: Array<Object> = [];
    constructor(streamId: string, ownerTag: string, audioTracks: Array<Object>, videoTracks: Array<Object>) {
        this.streamId = streamId;
        this.id = streamId;
        this.ownerTag = ownerTag;
        this.audioTracks = audioTracks;
        this.videoTracks = videoTracks;
    }
}
export class TracksReply {
    audioTracks: Array<Object> = [];
    videoTracks: Array<Object> = [];
    constructor(audioTracks: Array<Object>, videoTracks: Array<Object>) {
        this.audioTracks = audioTracks;
        this.videoTracks = videoTracks;
    }
}
export class DeviceReply {
    deviceId: string = '';
    groupId: string = '';
    kind: string = '';
    label: string = '';
    constructor(deviceId: string, groupId: string, kind: string, label: string) {
        this.deviceId = deviceId;
        this.groupId = groupId;
        this.kind = kind;
        this.label = label;
    }
}
export class DescriptionReply {
    sdp: string = '';
    type: string = '';
    constructor(sdp: string, type: string) {
        this.sdp = sdp;
        this.type = type;
    }
}
export class CandidateReply {
    candidate: string = '';
    sdpMid: string = '';
    sdpMLineIndex: number = 0;
    constructor(candidate: string, sdpMid: string, sdpMLineIndex: number) {
        this.candidate = candidate;
        this.sdpMid = sdpMid;
        this.sdpMLineIndex = sdpMLineIndex;
    }
}
export class SenderReply {
    id: string = '';
    trackId: string | null = null;
    kind: string | null = null;
    constructor(id: string, trackId: string | null, kind: string | null) {
        this.id = id;
        this.trackId = trackId;
        this.kind = kind;
    }
}
export class ReceiverReply {
    id: string = '';
    trackId: string = '';
    kind: string = '';
    constructor(id: string, trackId: string, kind: string) {
        this.id = id;
        this.trackId = trackId;
        this.kind = kind;
    }
}
export class TransceiverReply {
    transceiverId: string = '';
    mid: string | null = null;
    direction: string = '';
    currentDirection: string | null = null;
    sender: Object;
    receiver: Object;
    constructor(transceiverId: string, mid: string | null, direction: string, currentDirection: string | null, sender: Object, receiver: Object) {
        this.transceiverId = transceiverId;
        this.mid = mid;
        this.direction = direction;
        this.currentDirection = currentDirection;
        this.sender = sender;
        this.receiver = receiver;
    }
}
export class PeerEventReply {
    event: string = '';
    state: string | null = null;
    candidate: Object | null = null;
    track: Object | null = null;
    streams: Array<Object> | null = null;
    receiver: Object | null = null;
    transceiver: Object | null = null;
    id: number = -1;
    label: string | null = null;
    flutterId: string | null = null;
    constructor(event: string) {
        this.event = event;
    }
}
export class DataChannelEventReply {
    event: string = '';
    state: string | null = null;
    type: string | null = null;
    data: Object | null = null;
    constructor(event: string) {
        this.event = event;
    }
}
