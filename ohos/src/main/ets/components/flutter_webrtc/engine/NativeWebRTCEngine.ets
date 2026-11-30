import { EventChannel, Log } from '@ohos/flutter_ohos';
import type { BinaryMessenger, EventSink, MethodCall, MethodResult, SurfaceTextureEntry, TextureRegistry } from '@ohos/flutter_ohos';
import abilityAccessCtrl from '@ohos.abilityAccessCtrl';
import type common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import camera from '@ohos.multimedia.camera';
import media from '@ohos.multimedia.media';
import window from '@ohos.window';
import ohosAudio from '@ohos.multimedia.audio';
import webrtc from '@ohos/webrtc';
import type { AudioDeviceModule, AudioSource, DisplayMediaStreamOptions, MediaDeviceInfo, MediaDevices, MediaStream, MediaStreamConstraints, MediaStreamTrack, MediaTrackConstraints, MessageEvent, NativeVideoRenderer, PeerConnectionFactory, RTCDataChannel, RTCDataChannelEvent, RTCDataChannelInit, RTCIceCandidate, RTCIceCandidateInit, RTCConfiguration, RTCOfferOptions, RTCAnswerOptions, RTCPeerConnection, RTCPeerConnectionIceEvent, RTCRtpReceiver, RTCRtpSender, RTCTrackEvent, RTCRtpTransceiver, RTCRtpTransceiverDirection, RTCRtpTransceiverInit, RTCSdpType, RTCSessionDescription, RTCSessionDescriptionInit, RTCStats, RTCStatsReport } from '@ohos/webrtc/src/main/libohos_webrtc';
import type { Permissions } from '@ohos.abilityAccessCtrl';
import type { WebRTCEngine } from './WebRTCEngine';
import { CandidateReply, DataChannelEventReply, DataChannelReply, DescriptionReply, DeviceReply, PeerConnectionReply, PeerEventReply, ReceiverReply, SenderReply, SourcesReply, StateReply, StreamReply, TextureEventReply, TrackReply, TracksReply, TransceiverReply } from '../types/Replies';
type Dict = Object;

class StatRow {
    id: string = '';
    type: string = '';
    timestamp: number = 0;
    values: string = '';
}

class StatsReply {
    stats: Array<StatRow> = [];
}
const TAG = 'NativeWebRTCEngine';
const UNAVAILABLE_CODE = 'UNAVAILABLE';
const UNSUPPORTED_CODE = 'UNSUPPORTED';
const DEFAULT_VIDEO_WIDTH = 640;
const DEFAULT_VIDEO_HEIGHT = 480;
class StreamState {
    stream: MediaStream;
    ownerTag: string;
    constructor(stream: MediaStream, ownerTag: string) {
        this.stream = stream;
        this.ownerTag = ownerTag;
    }
}
class PeerConnectionState {
    dataChannels: Map<string, RTCDataChannel> = new Map();
    dataChannelEvents: Map<string, EventChannel> = new Map();
    dataChannelSinks: Map<string, EventSink> = new Map();
    senders: Map<string, RTCRtpSender> = new Map();
    receivers: Map<string, RTCRtpReceiver> = new Map();
    transceivers: Map<string, RTCRtpTransceiver> = new Map();
    eventSink: EventSink | null = null;
    eventChannel: EventChannel | null = null;
    pc: RTCPeerConnection;
    constructor(pc: RTCPeerConnection) {
        this.pc = pc;
    }
}
class SessionDescriptionArgs {
    sdp?: string;
    type?: string;
}
class VideoRendererState {
    entry: SurfaceTextureEntry;
    renderer: NativeVideoRenderer;
    eventChannel: EventChannel;
    eventSink: EventSink | null = null;
    width: number = DEFAULT_VIDEO_WIDTH;
    height: number = DEFAULT_VIDEO_HEIGHT;
    rotation: number = 0;
    firstFrameRendered: boolean = false;
    videoTrack: MediaStreamTrack | null = null;
    rendererInitialized: boolean = false;
    constructor(entry: SurfaceTextureEntry, renderer: NativeVideoRenderer, eventChannel: EventChannel) {
        this.entry = entry;
        this.renderer = renderer;
        this.eventChannel = eventChannel;
    }
}
class RecorderState {
    recorder: media.AVRecorder;
    renderer: NativeVideoRenderer;
    file: fs.File;
    path: string;
    constructor(recorder: media.AVRecorder, renderer: NativeVideoRenderer, file: fs.File, path: string) {
        this.recorder = recorder;
        this.renderer = renderer;
        this.file = file;
        this.path = path;
    }
}
class RecordingSize {
    width: number;
    height: number;
    constructor(width: number, height: number) {
        this.width = width;
        this.height = height;
    }
}
export default class NativeWebRTCEngine implements WebRTCEngine {
    private mediaDevices: MediaDevices | null = null;
    private cameraManager: camera.CameraManager | null = null;
    private audioDeviceModule: AudioDeviceModule | null = null;
    private peerConnectionFactory: PeerConnectionFactory | null = null;
    private streams: Map<string, StreamState> = new Map();
    private streamIds: Map<MediaStream, string> = new Map();
    private tracks: Map<string, MediaStreamTrack> = new Map();
    private trackIds: Map<MediaStreamTrack, string> = new Map();
    private peerConnections: Map<string, PeerConnectionState> = new Map();
    private renderers: Map<number, VideoRendererState> = new Map();
    private recorders: Map<number, RecorderState> = new Map();
    private nextPeerConnectionId: number = 1;
    private nextDataChannelId: number = 1;
    private nextStreamId: number = 1;
    private nextTrackId: number = 1;
    private nextKeyProviderId: number = 1;
    private nextDataPacketCryptorId: number = 1;
    private nextFrameCryptorId: number = 1;
    private messenger: BinaryMessenger;
    private textureRegistry: TextureRegistry;
    private applicationContext: common.Context | null;
    constructor(messenger: BinaryMessenger, textureRegistry: TextureRegistry, applicationContext: common.Context | null) {
        this.messenger = messenger;
        this.textureRegistry = textureRegistry;
        this.applicationContext = applicationContext;
    }
    setAbilityContext(applicationContext: common.Context | null): void {
        this.applicationContext = applicationContext;
    }
    handle(call: MethodCall, result: MethodResult): boolean {
        switch (call.method) {
            case 'initialize':
                this.initialize(result);
                return true;
            case 'getSources':
                this.getSources(result);
                return true;
            case 'getUserMedia':
                this.getUserMedia(call, result);
                return true;
            case 'getDisplayMedia':
                this.getDisplayMedia(call, result);
                return true;
            case 'requestCapturePermission':
                result.success(true);
                return true;
            case 'getDesktopSources':
                this.emptyDesktopSources(result);
                return true;
            case 'updateDesktopSources':
                this.desktopSourcesUpdated(result);
                return true;
            case 'getDesktopSourceThumbnail':
                result.success(null);
                return true;
            case 'startRecordToFile':
                this.startRecordToFile(call, result);
                return true;
            case 'stopRecordToFile':
                this.stopRecordToFile(call, result);
                return true;
            case 'createLocalMediaStream':
                this.createLocalMediaStream(result);
                return true;
            case 'createPeerConnection':
                this.createPeerConnection(call, result);
                return true;
            case 'createOffer':
                this.createOffer(call, result);
                return true;
            case 'createAnswer':
                this.createAnswer(call, result);
                return true;
            case 'setLocalDescription':
                this.setLocalDescription(call, result);
                return true;
            case 'setRemoteDescription':
                this.setRemoteDescription(call, result);
                return true;
            case 'getLocalDescription':
                this.getLocalDescription(call, result);
                return true;
            case 'getRemoteDescription':
                this.getRemoteDescription(call, result);
                return true;
            case 'addCandidate':
                this.addCandidate(call, result);
                return true;
            case 'addTrack':
                this.addTrack(call, result);
                return true;
            case 'removeTrack':
                this.removeTrack(call, result);
                return true;
            case 'addStream':
                this.addStream(call, result);
                return true;
            case 'removeStream':
                result.success(null);
                return true;
            case 'createDataChannel':
                this.createDataChannel(call, result);
                return true;
            case 'dataChannelSend':
                this.dataChannelSend(call, result);
                return true;
            case 'dataChannelClose':
                this.dataChannelClose(call, result);
                return true;
            case 'getStats':
                this.getStats(call, result);
                return true;
            case 'getSignalingState':
            case 'getIceGatheringState':
            case 'getIceConnectionState':
            case 'getConnectionState':
                this.getPeerConnectionState(call, result);
                return true;
            case 'setConfiguration':
                this.setConfiguration(call, result);
                return true;
            case 'restartIce':
                this.restartIce(call, result);
                return true;
            case 'peerConnectionClose':
            case 'peerConnectionDispose':
                this.closePeerConnection(call, result);
                return true;
            case 'getSenders':
                this.getSenders(call, result);
                return true;
            case 'getReceivers':
                this.getReceivers(call, result);
                return true;
            case 'getTransceivers':
                this.getTransceivers(call, result);
                return true;
            case 'addTransceiver':
                this.addTransceiver(call, result);
                return true;
            case 'rtpTransceiverSetDirection':
                this.rtpTransceiverSetDirection(call, result);
                return true;
            case 'rtpTransceiverStop':
                this.rtpTransceiverStop(call, result);
                return true;
            case 'rtpSenderReplaceTrack':
            case 'rtpSenderSetTrack':
                this.rtpSenderSetTrack(call, result);
                return true;
            case 'rtpSenderSetStreams':
                this.rtpSenderSetStreams(call, result);
                return true;
            case 'sendDtmf':
                result.success(null);
                return true;
            case 'canInsertDtmf':
                result.success(false);
                return true;
            case 'getRtpSenderCapabilities':
                this.getRtpCapabilities(call, result, true);
                return true;
            case 'getRtpReceiverCapabilities':
                this.getRtpCapabilities(call, result, false);
                return true;
            case 'mediaStreamAddTrack':
                this.mediaStreamAddTrack(call, result);
                return true;
            case 'mediaStreamRemoveTrack':
                this.mediaStreamRemoveTrack(call, result);
                return true;
            case 'mediaStreamGetTracks':
                this.mediaStreamGetTracks(call, result);
                return true;
            case 'mediaStreamTrackSetEnable':
                this.mediaStreamTrackSetEnable(call, result);
                return true;
            case 'mediaStreamTrackHasTorch':
                this.mediaStreamTrackHasTorch(result);
                return true;
            case 'mediaStreamTrackSetTorch':
                this.mediaStreamTrackSetTorch(call, result);
                return true;
            case 'mediaStreamTrackSwitchCamera':
                result.success(false);
                return true;
            case 'captureFrame':
                this.unsupported(call.method, 'captureFrame is not supported on OHOS yet', result);
                return true;
            case 'streamDispose':
            case 'mediaStreamDispose':
                this.streamDispose(call, result);
                return true;
            case 'trackDispose':
                this.trackDispose(call, result);
                return true;
            case 'setMicrophoneMute':
            case 'setMicrophoneMuted':
                this.setMicrophoneMuted(call, result);
                return true;
            case 'isMicrophoneMuted':
                result.success(false);
                return true;
            case 'setVolume':
                this.setVolume(call, result);
                return true;
            case 'selectAudioInput':
            case 'startLocalRecording':
            case 'stopLocalRecording':
            case 'setIsVoiceProcessingBypassed':
                result.success(null);
                return true;
            case 'isVoiceProcessingEnabled':
            case 'isVoiceProcessingBypassed':
                result.success(false);
                return true;
            case 'frameCryptorFactoryCreateKeyProvider':
                this.createKeyProvider(result);
                return true;
            case 'keyProviderSetSharedKey':
            case 'keyProviderSetKey':
                this.booleanResult(result, true);
                return true;
            case 'keyProviderRatchetSharedKey':
            case 'keyProviderExportSharedKey':
            case 'keyProviderRatchetKey':
            case 'keyProviderExportKey':
                this.keyProviderBytes(call, result);
                return true;
            case 'keyProviderSetSifTrailer':
            case 'keyProviderDispose':
                result.success(null);
                return true;
            case 'createDataPacketCryptor':
                this.createDataPacketCryptor(result);
                return true;
            case 'dataPacketCryptorEncrypt':
                this.dataPacketCryptorEncrypt(call, result);
                return true;
            case 'dataPacketCryptorDecrypt':
                this.dataPacketCryptorDecrypt(call, result);
                return true;
            case 'dataPacketCryptorDispose':
                result.success(null);
                return true;
            case 'frameCryptorFactoryCreateFrameCryptor':
                this.createFrameCryptor(result);
                return true;
            case 'frameCryptorSetKeyIndex':
            case 'frameCryptorSetEnabled':
            case 'frameCryptorDispose':
                this.booleanResult(result, true);
                return true;
            case 'frameCryptorGetKeyIndex':
                this.keyIndexResult(result);
                return true;
            case 'frameCryptorGetEnabled':
                this.enabledResult(result);
                return true;
            case 'setLogSeverity':
                result.success(null);
                return true;
            case 'ensureAudioSession':
                this.ensureAudioSession(result);
                return true;
            case 'selectAudioOutput':
            case 'setSpeakerphoneOn':
            case 'enableSpeakerphone':
            case 'enableSpeakerphoneButPreferBluetooth':
                this.enableSpeakerOutput(result);
                return true;
            case 'clearAndroidCommunicationDevice':
                result.success(null);
                return true;
            case 'keepScreenOn':
                this.keepScreenOn(true, result);
                return true;
            case 'keepScreenOff':
                this.keepScreenOn(false, result);
                return true;
            case 'createVideoRenderer':
                this.createVideoRenderer(result);
                return true;
            case 'videoRendererSetSrcObject':
                this.videoRendererSetSrcObject(call, result);
                return true;
            case 'videoRendererDispose':
                this.videoRendererDispose(call, result);
                return true;
            default:
                return false;
        }
    }
    dispose(): void {
        this.peerConnections.forEach((state: PeerConnectionState) => {
            state.pc.close();
        });
        this.peerConnections.clear();
        this.renderers.forEach((state: VideoRendererState) => {
            state.renderer.setVideoTrack(null);
            state.renderer.release();
            this.textureRegistry.unregisterTexture(state.entry.getTextureId());
        });
        this.renderers.clear();
        this.recorders.forEach((state: RecorderState) => {
            state.renderer.setVideoTrack(null);
            state.renderer.release();
            state.recorder.release().catch((error: Error): void => {
                Log.w(TAG, `release recorder failed: ${this.debugObject(error)}`);
            });
            fs.closeSync(state.file);
        });
        this.recorders.clear();
        this.streams.clear();
        this.tracks.clear();
        this.audioDeviceModule?.release();
        this.audioDeviceModule = null;
        this.peerConnectionFactory = null;
    }
    private initialize(result: MethodResult): void {
        Log.i(TAG, 'initialize.begin');
        if (this.peerConnectionFactory === null) {
            this.audioDeviceModule = new webrtc.AudioDeviceModule();
            this.attachAudioDeviceLogs(this.audioDeviceModule);
            this.peerConnectionFactory = new webrtc.PeerConnectionFactory({
                adm: this.audioDeviceModule
            });
            webrtc.PeerConnectionFactory.setDefault(this.peerConnectionFactory);
            Log.i(TAG, 'initialize.created peerConnectionFactory with AudioDeviceModule');
        }
        Log.i(TAG, 'initialize.done');
        result.success(null);
    }
    private ensureFactory(): PeerConnectionFactory {
        if (this.peerConnectionFactory === null) {
            Log.i(TAG, 'ensureFactory.create');
            this.audioDeviceModule = new webrtc.AudioDeviceModule();
            this.attachAudioDeviceLogs(this.audioDeviceModule);
            this.peerConnectionFactory = new webrtc.PeerConnectionFactory({
                adm: this.audioDeviceModule
            });
            webrtc.PeerConnectionFactory.setDefault(this.peerConnectionFactory);
            Log.i(TAG, 'ensureFactory.created peerConnectionFactory with AudioDeviceModule');
        }
        return this.peerConnectionFactory;
    }
    /** Routes audio to the built-in speaker using OHOS AudioRoutingManager. */
    private async routeToSpeaker(): Promise<void> {
        try {
            const mgr = ohosAudio.getAudioManager();
            const routing = mgr.getRoutingManager();
            if (routing !== null) {
                await routing.setCommunicationDevice(ohosAudio.CommunicationDeviceType.SPEAKER, true);
                Log.i(TAG, 'routeToSpeaker setCommunicationDevice SPEAKER=true');
            }
            else {
                Log.w(TAG, 'routeToSpeaker routingManager is null');
            }
        }
        catch (error) {
            Log.w(TAG, `routeToSpeaker failed: ${this.debugObject(error)}`);
        }
    }
    private ensureAudioSession(result: MethodResult): void {
        try {
            Log.i(TAG, 'ensureAudioSession.begin');
            this.ensureFactory();
            this.routeToSpeaker();
            this.audioDeviceModule?.setSpeakerMute(false);
            Log.i(TAG, 'ensureAudioSession.done speakerMute=false');
            result.success(null);
        }
        catch (error) {
            this.fail('ensureAudioSession', result, error);
        }
    }
    private enableSpeakerOutput(result: MethodResult): void {
        try {
            Log.i(TAG, 'enableSpeakerOutput.begin');
            this.ensureFactory();
            this.routeToSpeaker();
            this.audioDeviceModule?.setSpeakerMute(false);
            Log.i(TAG, 'enableSpeakerOutput.done speakerMute=false');
            result.success(null);
        }
        catch (error) {
            this.fail('enableSpeakerOutput', result, error);
        }
    }
    private async keepScreenOn(on: boolean, result: MethodResult): Promise<void> {
        try {
            if (this.applicationContext === null) {
                Log.w(TAG, 'keepScreenOn: no context');
                result.success(null);
                return;
            }
            const win = await window.getLastWindow(this.applicationContext);
            if (win !== null) {
                await win.setKeepScreenOn(on);
                Log.i(TAG, `keepScreenOn set=${on}`);
            }
            result.success(null);
        }
        catch (error) {
            Log.w(TAG, `keepScreenOn failed: ${this.debugObject(error)}`);
            result.success(null);
        }
    }
    private attachAudioDeviceLogs(adm: AudioDeviceModule): void {
        adm.oncapturerstatechange = (event: Object): void => {
            Log.i(TAG, `audio.capturer.state ${this.debugObject(event)}`);
        };
        adm.onrendererstatechange = (event: Object): void => {
            Log.i(TAG, `audio.renderer.state ${this.debugObject(event)}`);
        };
        adm.oncapturererror = (event: Object): void => {
            Log.e(TAG, `audio.capturer.error ${this.debugObject(event)}`);
        };
        adm.onrenderererror = (event: Object): void => {
            Log.e(TAG, `audio.renderer.error ${this.debugObject(event)}`);
        };
    }
    private ensureMediaDevices(): MediaDevices {
        if (this.mediaDevices === null) {
            this.mediaDevices = new webrtc.MediaDevices();
        }
        return this.mediaDevices;
    }
    private ensureCameraManager(): camera.CameraManager {
        if (this.applicationContext === null) {
            throw new Error('Ability context is not attached');
        }
        if (this.cameraManager === null) {
            this.cameraManager = camera.getCameraManager(this.applicationContext);
        }
        return this.cameraManager;
    }
    private mediaStreamTrackHasTorch(result: MethodResult): void {
        try {
            const cameraManager = this.ensureCameraManager();
            const supported = cameraManager.isTorchSupported() &&
                cameraManager.isTorchModeSupported(camera.TorchMode.ON) &&
                cameraManager.isTorchModeSupported(camera.TorchMode.OFF);
            Log.i(TAG, `mediaStreamTrackHasTorch supported=${supported}`);
            result.success(supported);
        }
        catch (error) {
            this.fail('mediaStreamTrackHasTorch', result, error);
        }
    }
    private mediaStreamTrackSetTorch(call: MethodCall, result: MethodResult): void {
        try {
            const trackId: string = call.argument('trackId');
            this.requireTrack(trackId);
            const enabled: boolean = call.argument('torch');
            const cameraManager = this.ensureCameraManager();
            if (!cameraManager.isTorchSupported()) {
                throw new Error('Torch is not supported by this device');
            }
            const mode = enabled ? camera.TorchMode.ON : camera.TorchMode.OFF;
            if (!cameraManager.isTorchModeSupported(mode)) {
                throw new Error(`Torch mode ${enabled ? 'ON' : 'OFF'} is not supported by this device`);
            }
            cameraManager.setTorchMode(mode);
            Log.i(TAG, `mediaStreamTrackSetTorch track=${trackId}, enabled=${enabled}`);
            result.success(null);
        }
        catch (error) {
            this.fail('mediaStreamTrackSetTorch', result, error);
        }
    }
    private async startRecordToFile(call: MethodCall, result: MethodResult): Promise<void> {
        let openedFile: fs.File | null = null;
        let recorder: media.AVRecorder | null = null;
        let recorderRenderer: NativeVideoRenderer | null = null;
        try {
            const path: string = call.argument('path');
            const recorderId: number = call.argument('recorderId');
            const videoTrackId: string | null = call.argument('videoTrackId');
            if (videoTrackId === null || videoTrackId === undefined || videoTrackId.length === 0) {
                throw new Error('No video track');
            }
            if (this.recorders.has(recorderId)) {
                throw new Error(`Recorder ${recorderId} is already started`);
            }
            const videoTrack = this.requireTrack(videoTrackId);
            const size = this.recordingSizeForTrack(videoTrackId);
            openedFile = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
            recorder = await media.createAVRecorder();
            const profile: media.AVRecorderProfile = {
                fileFormat: media.ContainerFormatType.CFT_MPEG_4,
                videoCodec: media.CodecMimeType.VIDEO_AVC,
                videoBitrate: 2000000,
                videoFrameWidth: size.width,
                videoFrameHeight: size.height,
                videoFrameRate: 30
            };
            const config: media.AVRecorderConfig = {
                videoSourceType: media.VideoSourceType.VIDEO_SOURCE_TYPE_SURFACE_YUV,
                profile: profile,
                url: `fd://${openedFile.fd}`,
                rotation: 0
            };
            await recorder.prepare(config);
            const surfaceId = await recorder.getInputSurface();
            recorderRenderer = new webrtc.NativeVideoRenderer();
            recorderRenderer.init(surfaceId);
            recorderRenderer.setScalingMode(0);
            recorderRenderer.setVideoTrack(videoTrack);
            await recorder.start();
            this.recorders.set(recorderId, new RecorderState(recorder, recorderRenderer, openedFile, path));
            Log.i(TAG, `startRecordToFile recorder=${recorderId}, track=${videoTrackId}, path=${path}, size=${size.width}x${size.height}`);
            result.success(null);
        }
        catch (error) {
            recorderRenderer?.setVideoTrack(null);
            recorderRenderer?.release();
            if (recorder !== null) {
                recorder.release().catch((releaseError: Error): void => {
                    Log.w(TAG, `release failed after startRecordToFile error: ${this.debugObject(releaseError)}`);
                });
            }
            if (openedFile !== null) {
                fs.closeSync(openedFile);
            }
            this.fail('startRecordToFile', result, error);
        }
    }
    private async stopRecordToFile(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const recorderId: number = call.argument('recorderId');
            const state = this.recorders.get(recorderId);
            if (state === undefined) {
                throw new Error(`Recorder ${recorderId} is not started`);
            }
            this.recorders.delete(recorderId);
            state.renderer.setVideoTrack(null);
            state.renderer.release();
            await state.recorder.stop();
            await state.recorder.release();
            fs.closeSync(state.file);
            Log.i(TAG, `stopRecordToFile recorder=${recorderId}, path=${state.path}`);
            result.success(null);
        }
        catch (error) {
            this.fail('stopRecordToFile', result, error);
        }
    }
    private recordingSizeForTrack(trackId: string): RecordingSize {
        let width = 480;
        let height = 640;
        this.renderers.forEach((state: VideoRendererState) => {
            if (state.videoTrack?.id === trackId && state.width > 0 && state.height > 0) {
                width = Math.round(state.width);
                height = Math.round(state.height);
            }
        });
        return new RecordingSize(width, height);
    }
    private emptyDesktopSources(result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('sources', new Array<Object>());
        result.success(reply);
    }
    private desktopSourcesUpdated(result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('result', true);
        result.success(reply);
    }
    private createKeyProvider(result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('keyProviderId', `ohos_key_provider_${this.nextKeyProviderId++}`);
        result.success(reply);
    }
    private createDataPacketCryptor(result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('dataCryptorId', `ohos_data_packet_cryptor_${this.nextDataPacketCryptorId++}`);
        result.success(reply);
    }
    private dataPacketCryptorEncrypt(call: MethodCall, result: MethodResult): void {
        const reply = new Map<string, Object>();
        const data: Object = call.argument('data');
        const keyIndex: number = call.argument('keyIndex');
        reply.set('data', data);
        reply.set('keyIndex', keyIndex);
        reply.set('iv', new Uint8Array(0));
        result.success(reply);
    }
    private dataPacketCryptorDecrypt(call: MethodCall, result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('data', call.argument('data'));
        result.success(reply);
    }
    private createFrameCryptor(result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('frameCryptorId', `ohos_frame_cryptor_${this.nextFrameCryptorId++}`);
        result.success(reply);
    }
    private booleanResult(result: MethodResult, value: boolean): void {
        const reply = new Map<string, Object>();
        reply.set('result', value);
        result.success(reply);
    }
    private keyIndexResult(result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('keyIndex', 0);
        result.success(reply);
    }
    private enabledResult(result: MethodResult): void {
        const reply = new Map<string, Object>();
        reply.set('enabled', false);
        result.success(reply);
    }
    private keyProviderBytes(call: MethodCall, result: MethodResult): void {
        const reply = new Map<string, Object>();
        const key = this.mapGet(call.argument('keyProviderOptions'), 'sharedKey') ?? new Uint8Array(0);
        reply.set('result', key);
        result.success(reply);
    }
    private async getSources(result: MethodResult): Promise<void> {
        try {
            const devices: MediaDeviceInfo[] = await this.ensureMediaDevices().enumerateDevices();
            const sources = new Array<Object>();
            devices.forEach((device: MediaDeviceInfo) => sources.push(this.deviceToMap(device)));
            const reply = new SourcesReply();
            reply.sources = sources;
            result.success(reply);
        }
        catch (error) {
            this.fail('getSources', result, error);
        }
    }
    private mapGet(source: Object | null | undefined, key: string): Object | null {
        if (source === null || source === undefined) {
            return null;
        }
        if (source instanceof Map) {
            const value = (source as Map<string, Object>).get(key);
            return value ?? null;
        }
        return (source as Record<string, Object>)[key] ?? null;
    }
    private numberValue(value: Object | null): number | undefined {
        if (value === null) {
            return undefined;
        }
        if (typeof value === 'number') {
            return value;
        }
        if (typeof value === 'string') {
            const parsed = Number(value);
            return Number.isNaN(parsed) ? undefined : parsed;
        }
        return undefined;
    }
    private stringValue(value: Object | null): string | undefined {
        return typeof value === 'string' ? value : undefined;
    }
    private exactStringValue(value: Object | null): string | undefined {
        if (typeof value === 'string') {
            return value;
        }
        return this.stringValue(this.mapGet(value, 'exact'));
    }
    private optionalSourceId(value: Object | null): string | undefined {
        const optional = this.mapGet(value, 'optional');
        if (!Array.isArray(optional)) {
            return undefined;
        }
        for (let index = 0; index < optional.length; index++) {
            const sourceId = this.stringValue(this.mapGet(optional[index], 'sourceId'));
            if (sourceId !== undefined) {
                return sourceId;
            }
        }
        return undefined;
    }
    private normalizeTrackConstraints(value: Object | null): boolean | MediaTrackConstraints {
        if (value === null) {
            return false;
        }
        if (typeof value === 'boolean') {
            return value;
        }
        const mandatory = this.mapGet(value, 'mandatory');
        const constraints: MediaTrackConstraints = {};
        const width = this.numberValue(this.mapGet(mandatory, 'minWidth')) ??
            this.numberValue(this.mapGet(mandatory, 'width')) ??
            this.numberValue(this.mapGet(value, 'width'));
        const height = this.numberValue(this.mapGet(mandatory, 'minHeight')) ??
            this.numberValue(this.mapGet(mandatory, 'height')) ??
            this.numberValue(this.mapGet(value, 'height'));
        const frameRate = this.numberValue(this.mapGet(mandatory, 'minFrameRate')) ??
            this.numberValue(this.mapGet(mandatory, 'frameRate')) ??
            this.numberValue(this.mapGet(value, 'frameRate'));
        const facingMode = this.exactStringValue(this.mapGet(value, 'facingMode'));
        const deviceId = this.exactStringValue(this.mapGet(value, 'deviceId')) ??
            this.optionalSourceId(value);
        if (width !== undefined) {
            constraints.width = width;
        }
        if (height !== undefined) {
            constraints.height = height;
        }
        if (frameRate !== undefined) {
            constraints.frameRate = frameRate;
        }
        if (facingMode !== undefined) {
            constraints.facingMode = facingMode;
        }
        if (deviceId !== undefined) {
            constraints.deviceId = deviceId;
        }
        return constraints;
    }
    private normalizeMediaStreamConstraints(raw: Object | null): MediaStreamConstraints | undefined {
        if (raw === null) {
            return undefined;
        }
        const constraints: MediaStreamConstraints = {};
        const audio = this.mapGet(raw, 'audio');
        const video = this.mapGet(raw, 'video');
        constraints.audio = this.normalizeTrackConstraints(audio);
        constraints.video = this.normalizeTrackConstraints(video);
        return constraints;
    }
    private async requestMediaPermissions(constraints: MediaStreamConstraints | undefined): Promise<void> {
        if (this.applicationContext === null) {
            return;
        }
        const permissions = new Array<Permissions>();
        if (constraints?.video !== undefined && constraints.video !== false) {
            permissions.push('ohos.permission.CAMERA');
        }
        if (constraints?.audio !== undefined && constraints.audio !== false) {
            permissions.push('ohos.permission.MICROPHONE');
        }
        if (permissions.length === 0) {
            return;
        }
        const manager = abilityAccessCtrl.createAtManager();
        const permissionResult = await manager.requestPermissionsFromUser(this.applicationContext, permissions);
        for (let index = 0; index < permissionResult.authResults.length; index++) {
            if (permissionResult.authResults[index] !== 0) {
                throw new Error(`permission denied: ${permissionResult.permissions[index]}`);
            }
        }
    }
    private async getUserMedia(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const constraints = this.normalizeMediaStreamConstraints(call.argument('constraints'));
            Log.i(TAG, `getUserMedia.begin constraints=${this.debugObject(constraints)}`);
            await this.requestMediaPermissions(constraints);
            Log.i(TAG, 'getUserMedia.permissions.granted');
            const stream: MediaStream = await this.createUserMediaStream(constraints);
            const reply = this.registerStream(stream, 'local');
            Log.i(TAG, `getUserMedia.done stream=${this.debugObject(reply)}`);
            result.success(reply);
        }
        catch (error) {
            this.fail('getUserMedia', result, error);
        }
    }
    private emptyTrackConstraints(): MediaTrackConstraints {
        return {};
    }
    /**
     * Creates a MediaStream from the given constraints.
     * Audio: tries factory.createAudioSource(). If it throws, skips audio only.
     * Video: always uses factory.createVideoSource().
     */
    private createUserMediaStream(constraints: MediaStreamConstraints | undefined): MediaStream {
        const factory = this.ensureFactory();
        const tracks = new Array<MediaStreamTrack>();
        if (constraints?.audio !== undefined && constraints.audio !== false) {
            try {
                const audioConstraints = typeof constraints.audio === 'boolean' ? this.emptyTrackConstraints() : constraints.audio;
                const audioSource: AudioSource = factory.createAudioSource(audioConstraints);
                const audioTrack = factory.createAudioTrack(`audio-${this.nextTrackId++}`, audioSource);
                Log.i(TAG, `createUserMediaStream.audioTrack id=${this.trackIdentifier(audioTrack)}, enabled=${audioTrack.enabled}, state=${audioTrack.readyState}`);
                tracks.push(audioTrack);
            }
            catch (error) {
                Log.w(TAG, `createUserMediaStream.audioTrack.failed error=${this.debugObject(error)}`);
                // Audio unavailable - continue with video only.
            }
        }
        if (constraints?.video !== undefined && constraints.video !== false) {
            try {
                const videoConstraints = typeof constraints.video === 'boolean' ? this.emptyTrackConstraints() : constraints.video;
                const videoSource = factory.createVideoSource(videoConstraints);
                const videoTrack = factory.createVideoTrack(`video-${this.nextTrackId++}`, videoSource);
                Log.i(TAG, `createUserMediaStream.videoTrack id=${this.trackIdentifier(videoTrack)}, enabled=${videoTrack.enabled}, state=${videoTrack.readyState}, constraints=${this.debugObject(videoConstraints)}`);
                tracks.push(videoTrack);
            }
            catch (error) {
                Log.w(TAG, `createUserMediaStream.videoTrack.failed error=${this.debugObject(error)}`);
            }
        }
        if (tracks.length === 0) {
            throw new Error('getUserMedia requires audio or video constraints');
        }
        Log.i(TAG, `createUserMediaStream.done trackCount=${tracks.length}`);
        return new webrtc.MediaStream(tracks);
    }
    private async getDisplayMedia(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const constraints: DisplayMediaStreamOptions | undefined = call.argument('constraints');
            const stream: MediaStream = await this.ensureMediaDevices().getDisplayMedia(constraints);
            result.success(this.registerStream(stream, 'local'));
        }
        catch (error) {
            this.fail('getDisplayMedia', result, error);
        }
    }
    private createLocalMediaStream(result: MethodResult): void {
        const stream: MediaStream = new webrtc.MediaStream(new Array<MediaStreamTrack>());
        result.success(this.registerStream(stream, 'local'));
    }
    private createPeerConnection(call: MethodCall, result: MethodResult): void {
        try {
            const config: RTCConfiguration | undefined = call.argument('configuration');
            Log.i(TAG, `createPeerConnection.begin config=${this.debugObject(config)}`);
            const pc: RTCPeerConnection = this.ensureFactory().createPeerConnection(config ?? {});
            const id = `PC${this.nextPeerConnectionId++}`;
            const state = new PeerConnectionState(pc);
            this.peerConnections.set(id, state);
            this.registerPeerConnectionEvents(id, state);
            Log.i(TAG, `createPeerConnection.done id=${id}`);
            result.success(new PeerConnectionReply(id));
        }
        catch (error) {
            this.fail('createPeerConnection', result, error);
        }
    }
    private async createOffer(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const state = this.requirePeerConnection(call);
            const constraints: RTCOfferOptions | undefined = call.argument('constraints');
            Log.i(TAG, `createOffer.begin constraints=${this.debugObject(constraints)}`);
            const offer: RTCSessionDescriptionInit = await state.pc.createOffer(constraints);
            Log.i(TAG, `createOffer.done type=${offer.type}, sdpLength=${offer.sdp?.length ?? 0}`);
            result.success(this.descriptionToMap(offer));
        }
        catch (error) {
            this.fail('createOffer', result, error);
        }
    }
    private async createAnswer(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const state = this.requirePeerConnection(call);
            const constraints: RTCAnswerOptions | undefined = call.argument('constraints');
            Log.i(TAG, `createAnswer.begin constraints=${this.debugObject(constraints)}`);
            const answer: RTCSessionDescriptionInit = await state.pc.createAnswer(constraints);
            Log.i(TAG, `createAnswer.done type=${answer.type}, sdpLength=${answer.sdp?.length ?? 0}`);
            result.success(this.descriptionToMap(answer));
        }
        catch (error) {
            this.fail('createAnswer', result, error);
        }
    }
    private async setLocalDescription(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const description: RTCSessionDescriptionInit = this.normalizeSessionDescription(call.argument('description'));
            Log.i(TAG, `setLocalDescription.begin type=${description.type}, sdpLength=${description.sdp?.length ?? 0}`);
            await this.requirePeerConnection(call).pc.setLocalDescription(description);
            Log.i(TAG, `setLocalDescription.done type=${description.type}`);
            result.success(null);
        }
        catch (error) {
            this.fail('setLocalDescription', result, error);
        }
    }
    private async setRemoteDescription(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const description: RTCSessionDescriptionInit = this.normalizeSessionDescription(call.argument('description'));
            Log.i(TAG, `setRemoteDescription.begin type=${description.type}, sdpLength=${description.sdp?.length ?? 0}`);
            await this.requirePeerConnection(call).pc.setRemoteDescription(description);
            Log.i(TAG, `setRemoteDescription.done type=${description.type}`);
            result.success(null);
        }
        catch (error) {
            this.fail('setRemoteDescription', result, error);
        }
    }
    private getLocalDescription(call: MethodCall, result: MethodResult): void {
        try {
            result.success(this.descriptionToMap(this.requirePeerConnection(call).pc.localDescription));
        }
        catch {
            this.fail('getLocalDescription', result);
        }
    }
    private getRemoteDescription(call: MethodCall, result: MethodResult): void {
        try {
            result.success(this.descriptionToMap(this.requirePeerConnection(call).pc.remoteDescription));
        }
        catch {
            this.fail('getRemoteDescription', result);
        }
    }
    private async addCandidate(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const candidate: RTCIceCandidateInit | null = this.normalizeIceCandidate(call.argument('candidate'));
            if (candidate === null) {
                Log.i(TAG, 'addCandidate.skip_empty');
                result.success(null);
                return;
            }
            Log.i(TAG, `addCandidate.begin candidateLength=${candidate.candidate.length}, sdpMid=${candidate.sdpMid}, sdpMLineIndex=${candidate.sdpMLineIndex}`);
            await this.requirePeerConnection(call).pc.addIceCandidate(candidate);
            Log.i(TAG, 'addCandidate.done');
            result.success(null);
        }
        catch (error) {
            this.fail('addCandidate', result, error);
        }
    }
    private addTrack(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const trackId: string = call.argument('trackId');
            const track = this.requireTrack(trackId);
            const callStreamIds: string[] | null = call.argument('streamIds');
            const streamIds: string[] = callStreamIds ?? [];
            const streams = new Array<MediaStream>();
            streamIds.forEach((id: string) => {
                const streamState: StreamState | undefined = this.streams.get(id);
                const stream: MediaStream | undefined = streamState?.stream;
                if (stream !== undefined) {
                    streams.push(stream);
                }
            });
            const sender: RTCRtpSender = state.pc.addTrack(track, ...streams);
            const senderId = this.senderId(sender);
            state.senders.set(senderId, sender);
            Log.i(TAG, `addTrack.done track=${trackId}, kind=${track.kind}, enabled=${track.enabled}, streamCount=${streams.length}, sender=${senderId}`);
            result.success(this.senderToMap(sender));
        }
        catch (error) {
            this.fail('addTrack', result, error);
        }
    }
    private removeTrack(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const senderId: string = call.argument('senderId');
            const sender: RTCRtpSender | undefined = state.senders.get(senderId);
            if (sender !== undefined) {
                state.pc.removeTrack(sender);
            }
            result.success(null);
        }
        catch {
            this.fail('removeTrack', result);
        }
    }
    private addStream(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const streamId: string = call.argument('streamId');
            const stream = this.requireStream(streamId);
            stream.getTracks().forEach((track: MediaStreamTrack) => {
                const sender: RTCRtpSender = state.pc.addTrack(track, stream);
                state.senders.set(this.senderId(sender), sender);
            });
            result.success(null);
        }
        catch {
            this.fail('addStream', result);
        }
    }
    private createDataChannel(call: MethodCall, result: MethodResult): void {
        try {
            const peerConnectionId: string = call.argument('peerConnectionId');
            const state: PeerConnectionState = this.requirePeerConnectionById(peerConnectionId);
            const label: string = call.argument('label');
            const options: RTCDataChannelInit | undefined = call.argument('dataChannelDict');
            const channel: RTCDataChannel = state.pc.createDataChannel(label, options);
            const flutterId = `${this.nextDataChannelId++}`;
            state.dataChannels.set(flutterId, channel);
            this.registerDataChannelEvents(peerConnectionId, flutterId, state, channel);
            result.success(new DataChannelReply(channel.id ?? -1, channel.label, flutterId));
        }
        catch {
            this.fail('createDataChannel', result);
        }
    }
    private dataChannelSend(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const dataChannelId: string = call.argument('dataChannelId');
            const channel = this.requireDataChannel(state, dataChannelId);
            const data: Object = call.argument('data');
            // The Flutter codec hands byte arrays over as Uint8Array, while
            // @ohos/webrtc's send() takes ArrayBuffer. Passing the view itself
            // throws and makes every binary frame disappear.
            if (typeof data === 'string') {
                channel.send(data as string);
            }
            else if (data instanceof ArrayBuffer) {
                channel.send(data);
            }
            else if (data instanceof Uint8Array) {
                const view: Uint8Array = data as Uint8Array;
                channel.send(view.buffer.slice(view.byteOffset, view.byteOffset + view.byteLength));
            }
            else {
                throw new Error('unsupported data channel payload');
            }
            result.success(null);
        }
        catch {
            this.fail('dataChannelSend', result);
        }
    }
    private getStats(call: MethodCall, result: MethodResult): void {
        // Dart's getStats expects {stats: [{id, type, timestamp, values}]}. Values
        // travel as JSON: ArkTS strict mode cannot index an RTCStats interface.
        try {
            const state = this.requirePeerConnection(call);
            state.pc.getStats().then((report: RTCStatsReport): void => {
                const reply = new StatsReply();
                report.stats.forEach((stat: RTCStats, key: string): void => {
                    const row = new StatRow();
                    row.id = stat.id ?? key;
                    row.type = stat.type;
                    row.timestamp = (typeof stat.timestamp === 'number') ? stat.timestamp : Date.now();
                    row.values = JSON.stringify(stat);
                    reply.stats.push(row);
                });
                result.success(reply);
            }).catch((error: Error): void => {
                Log.e(TAG, `getStats failed: ${error.message}`);
                this.fail('getStats', result);
            });
        }
        catch {
            this.fail('getStats', result);
        }
    }
    private dataChannelClose(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const dataChannelId: string = call.argument('dataChannelId');
            this.requireDataChannel(state, dataChannelId).close();
            result.success(null);
        }
        catch {
            this.fail('dataChannelClose', result);
        }
    }
    private getPeerConnectionState(call: MethodCall, result: MethodResult): void {
        try {
            const pc: RTCPeerConnection = this.requirePeerConnection(call).pc;
            let state: string = pc.connectionState;
            if (call.method === 'getSignalingState') {
                state = pc.signalingState;
            }
            else if (call.method === 'getIceGatheringState') {
                state = pc.iceGatheringState;
            }
            else if (call.method === 'getIceConnectionState') {
                state = pc.iceConnectionState;
            }
            result.success(new StateReply(state));
        }
        catch {
            this.fail(call.method, result);
        }
    }
    private setConfiguration(call: MethodCall, result: MethodResult): void {
        try {
            const configuration: RTCConfiguration | undefined = call.argument('configuration');
            this.requirePeerConnection(call).pc.setConfiguration(configuration);
            result.success(null);
        }
        catch {
            this.fail('setConfiguration', result);
        }
    }
    private restartIce(call: MethodCall, result: MethodResult): void {
        try {
            this.requirePeerConnection(call).pc.restartIce();
            result.success(null);
        }
        catch {
            this.fail('restartIce', result);
        }
    }
    private closePeerConnection(call: MethodCall, result: MethodResult): void {
        const peerConnectionId: string = call.argument('peerConnectionId');
        const state: PeerConnectionState | undefined = this.peerConnections.get(peerConnectionId);
        state?.pc.close();
        this.peerConnections.delete(peerConnectionId);
        result.success(null);
    }
    private getSenders(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const senders: RTCRtpSender[] = state.pc.getSenders();
            senders.forEach((sender: RTCRtpSender) => state.senders.set(this.senderId(sender), sender));
            const replies = new Array<Object>();
            senders.forEach((sender: RTCRtpSender) => replies.push(this.senderToMap(sender)));
            result.success(replies);
        }
        catch {
            this.fail('getSenders', result);
        }
    }
    private getReceivers(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const receivers: RTCRtpReceiver[] = state.pc.getReceivers();
            receivers.forEach((receiver: RTCRtpReceiver) => state.receivers.set(this.receiverId(receiver), receiver));
            const replies = new Array<Object>();
            receivers.forEach((receiver: RTCRtpReceiver) => replies.push(this.receiverToMap(receiver)));
            result.success(replies);
        }
        catch {
            this.fail('getReceivers', result);
        }
    }
    private getTransceivers(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const transceivers: RTCRtpTransceiver[] = state.pc.getTransceivers();
            transceivers.forEach((transceiver: RTCRtpTransceiver) => state.transceivers.set(this.transceiverId(transceiver), transceiver));
            const replies = new Array<Object>();
            transceivers.forEach((transceiver: RTCRtpTransceiver) => replies.push(this.transceiverToMap(transceiver)));
            result.success(replies);
        }
        catch {
            this.fail('getTransceivers', result);
        }
    }
    private addTransceiver(call: MethodCall, result: MethodResult): void {
        try {
            const state = this.requirePeerConnection(call);
            const init: RTCRtpTransceiverInit | undefined = call.argument('transceiverInit');
            const trackId: string | null = call.argument('trackId');
            const mediaType: string | null = call.argument('mediaType');
            const transceiver: RTCRtpTransceiver = state.pc.addTransceiver(trackId !== null ? this.requireTrack(trackId) : (mediaType ?? 'video'), init);
            state.transceivers.set(this.transceiverId(transceiver), transceiver);
            result.success(this.transceiverToMap(transceiver));
        }
        catch {
            this.fail('addTransceiver', result);
        }
    }
    private rtpTransceiverSetDirection(call: MethodCall, result: MethodResult): void {
        try {
            const transceiver = this.requireTransceiver(call);
            const direction: RTCRtpTransceiverDirection = call.argument('direction');
            transceiver.direction = direction;
            result.success(null);
        }
        catch {
            this.fail('rtpTransceiverSetDirection', result);
        }
    }
    private rtpTransceiverStop(call: MethodCall, result: MethodResult): void {
        try {
            this.requireTransceiver(call).stop();
            result.success(null);
        }
        catch {
            this.fail('rtpTransceiverStop', result);
        }
    }
    private async rtpSenderSetTrack(call: MethodCall, result: MethodResult): Promise<void> {
        try {
            const sender = this.requireSender(call);
            const trackId: string | null = call.argument('trackId');
            await sender.replaceTrack(trackId === null ? null : this.requireTrack(trackId));
            result.success(null);
        }
        catch {
            this.fail(call.method, result);
        }
    }
    private rtpSenderSetStreams(call: MethodCall, result: MethodResult): void {
        try {
            const callStreamIds: string[] | null = call.argument('streamIds');
            const streamIds: string[] = callStreamIds ?? [];
            const streams = new Array<MediaStream>();
            streamIds.forEach((id: string) => streams.push(this.requireStream(id)));
            this.requireSender(call).setStreams(...streams);
            result.success(null);
        }
        catch {
            this.fail('rtpSenderSetStreams', result);
        }
    }
    private getRtpCapabilities(call: MethodCall, result: MethodResult, sender: boolean): void {
        const kind: string = call.argument('kind');
        const capabilities: Object | null = sender ? webrtc.RTCRtpSender.getCapabilities(kind) : webrtc.RTCRtpReceiver.getCapabilities(kind);
        result.success(capabilities);
    }
    private mediaStreamAddTrack(call: MethodCall, result: MethodResult): void {
        try {
            const streamId: string = call.argument('streamId');
            const trackId: string = call.argument('trackId');
            this.requireStream(streamId).addTrack(this.requireTrack(trackId));
            result.success(null);
        }
        catch {
            this.fail('mediaStreamAddTrack', result);
        }
    }
    private mediaStreamRemoveTrack(call: MethodCall, result: MethodResult): void {
        try {
            const streamId: string = call.argument('streamId');
            const trackId: string = call.argument('trackId');
            this.requireStream(streamId).removeTrack(this.requireTrack(trackId));
            result.success(null);
        }
        catch {
            this.fail('mediaStreamRemoveTrack', result);
        }
    }
    private mediaStreamGetTracks(call: MethodCall, result: MethodResult): void {
        try {
            const streamId: string = call.argument('streamId');
            const stream = this.requireStream(streamId);
            const audioTracks = new Array<Object>();
            const videoTracks = new Array<Object>();
            stream.getAudioTracks().forEach((track: MediaStreamTrack) => audioTracks.push(this.trackToMap(track, false)));
            stream.getVideoTracks().forEach((track: MediaStreamTrack) => videoTracks.push(this.trackToMap(track, false)));
            result.success(new TracksReply(audioTracks, videoTracks));
        }
        catch {
            this.fail('mediaStreamGetTracks', result);
        }
    }
    private mediaStreamTrackSetEnable(call: MethodCall, result: MethodResult): void {
        try {
            const trackId: string = call.argument('trackId');
            const enabled: boolean = call.argument('enabled');
            this.requireTrack(trackId).enabled = enabled;
            result.success(null);
        }
        catch {
            this.fail('mediaStreamTrackSetEnable', result);
        }
    }
    private streamDispose(call: MethodCall, result: MethodResult): void {
        const streamId: string = call.argument('streamId');
        this.streams.delete(streamId);
        result.success(null);
    }
    private trackDispose(call: MethodCall, result: MethodResult): void {
        const trackId: string = call.argument('trackId');
        this.tracks.get(trackId)?.stop();
        this.tracks.delete(trackId);
        result.success(null);
    }
    private setMicrophoneMuted(call: MethodCall, result: MethodResult): void {
        let mute: boolean = false;
        if (call.hasArgument('mute')) {
            mute = call.argument('mute');
        }
        else if (call.hasArgument('muted')) {
            mute = call.argument('muted');
        }
        this.audioDeviceModule?.setMicrophoneMute(mute);
        result.success(null);
    }
    private setVolume(call: MethodCall, result: MethodResult): void {
        try {
            const trackId: string = call.argument('trackId');
            const track = this.requireTrack(trackId);
            const source: Object | null = track.getSource();
            if (source !== null && track.kind === 'audio') {
                const volume: number = call.argument('volume');
                (source as AudioSource).setVolume(volume);
            }
            result.success(null);
        }
        catch {
            this.fail('setVolume', result);
        }
    }
    private createVideoRenderer(result: MethodResult): void {
        try {
            const nextTextureId: number = this.textureRegistry.getTextureId();
            const entry: SurfaceTextureEntry = this.textureRegistry.registerTexture(nextTextureId);
            const textureId: number = entry.getTextureId();
            // Initial buffer at default size. The renderer is created at this
            // size. On the first frame, the renderer will be re-created at
            // the actual frame dimensions (mirrors Android's approach of
            // creating the EGL surface in onFrame() at the rotated size).
            this.textureRegistry.setTextureBufferSize(textureId, DEFAULT_VIDEO_WIDTH, DEFAULT_VIDEO_HEIGHT);
            this.textureRegistry.notifyTextureResizing(textureId, DEFAULT_VIDEO_WIDTH, DEFAULT_VIDEO_HEIGHT);
            const renderer: NativeVideoRenderer = new webrtc.NativeVideoRenderer();
            renderer.init(`${entry.getSurfaceId()}`);
            renderer.setScalingMode(0);
            const eventChannel = new EventChannel(this.messenger, `FlutterWebRTC/Texture${textureId}`);
            const state = new VideoRendererState(entry, renderer, eventChannel);
            eventChannel.setStreamHandler({
                onListen: (arguments_: Object, events: EventSink): void => {
                    state.eventSink = events;
                    if (state.firstFrameRendered) {
                        state.eventSink?.success(new TextureEventReply('didFirstFrameRendered', textureId, state.width, state.height));
                    }
                },
                onCancel: (arguments_: Object): void => {
                    state.eventSink = null;
                }
            });
            // Use a named function so we can re-assign it to the re-created renderer.
            const frameCallback = (event: Object): void => {
                const widthValue = this.numberValue(this.mapGet(event, 'width')) ??
                    this.numberValue(this.mapGet(event, 'videoWidth')) ??
                    this.numberValue(this.mapGet(event, 'w'));
                const heightValue = this.numberValue(this.mapGet(event, 'height')) ??
                    this.numberValue(this.mapGet(event, 'videoHeight')) ??
                    this.numberValue(this.mapGet(event, 'h'));
                const rotationValue = this.numberValue(this.mapGet(event, 'rotation')) ??
                    this.numberValue(this.mapGet(event, 'videoRotation'));
                const frameWidth = widthValue ?? DEFAULT_VIDEO_WIDTH;
                const frameHeight = heightValue ?? DEFAULT_VIDEO_HEIGHT;
                let width = frameWidth;
                let height = frameHeight;
                Log.i(TAG, `onFrameResolutionChanged textureId=${textureId}, raw=${this.debugObject(event)}, parsed width=${widthValue}, height=${heightValue}, rotation=${rotationValue}`);
                if (widthValue === undefined || heightValue === undefined) {
                    Log.w(TAG, `onFrameResolutionChanged textureId=${textureId} has no usable width/height, fallback=${width}x${height}`);
                }
                // OHOS currently reports local camera frames as landscape with
                // rotation=0, while Android reports the same physical preview
                // as 640x480 + rotation=90 and Flutter lays it out as 480x640.
                // Mirror Android's displayed dimensions here instead of
                // exposing the raw landscape buffer to Dart.
                if (frameWidth > frameHeight) {
                    width = frameHeight;
                    height = frameWidth;
                    Log.i(TAG, `onFrameResolutionChanged textureId=${textureId} inferred portrait display=${width}x${height} from frame=${frameWidth}x${frameHeight}, rotation=${rotationValue}`);
                }
                // On first frame, re-create the renderer at the correct size.
                // Android does this in SurfaceTextureRenderer.onFrame():
                // calls producer.setSize(rotatedW, rotatedH) then creates a
                // new EGL surface at those dimensions.
                if (!state.rendererInitialized) {
                    state.rendererInitialized = true;
                    this.textureRegistry.setTextureBufferSize(textureId, width, height);
                    this.textureRegistry.notifyTextureResizing(textureId, width, height);
                    state.renderer.setVideoTrack(null);
                    state.renderer.release();
                    const newRenderer = new webrtc.NativeVideoRenderer();
                    newRenderer.init(`${entry.getSurfaceId()}`);
                    newRenderer.setScalingMode(0);
                    newRenderer.onFrameResolutionChanged = frameCallback;
                    state.renderer = newRenderer;
                    if (state.videoTrack !== null) {
                        newRenderer.setVideoTrack(state.videoTrack);
                    }
                    Log.i(TAG, `onFrameResolutionChanged textureId=${textureId} re-initialized renderer at ${width}x${height}`);
                }
                state.width = width;
                state.height = height;
                this.emitTextureSize(textureId, state);
                state.rotation = 0;
                if (!state.firstFrameRendered) {
                    state.firstFrameRendered = true;
                    state.eventSink?.success(new TextureEventReply('didFirstFrameRendered', textureId, width, height));
                }
            };
            renderer.onFrameResolutionChanged = frameCallback;
            this.renderers.set(textureId, state);
            const reply = new Map<string, Object>();
            reply.set('textureId', textureId);
            result.success(reply);
        }
        catch (error) {
            this.fail('createVideoRenderer', result, error);
        }
    }
    private videoRendererSetSrcObject(call: MethodCall, result: MethodResult): void {
        try {
            const textureId: number = call.argument('textureId');
            const rendererState: VideoRendererState | undefined = this.renderers.get(textureId);
            if (rendererState === undefined) {
                this.unsupported('videoRendererSetSrcObject', `renderer ${textureId} not found`, result);
                return;
            }
            const streamId: string | null | undefined = call.argument('streamId');
            const trackId: string | null | undefined = call.argument('trackId');
            if (streamId === null || streamId === undefined || streamId.length === 0) {
                rendererState.renderer.setVideoTrack(null);
                rendererState.videoTrack = null;
                Log.i(TAG, `videoRendererSetSrcObject.clear textureId=${textureId}`);
                result.success(null);
                return;
            }
            let videoTrack: MediaStreamTrack | null = null;
            if (trackId !== null && trackId !== undefined && trackId !== '0') {
                videoTrack = this.requireTrack(trackId);
            }
            else {
                const stream: MediaStream = this.requireStream(streamId);
                const videoTracks: MediaStreamTrack[] = stream.getVideoTracks();
                if (videoTracks.length > 0) {
                    videoTrack = videoTracks[0];
                }
            }
            if (videoTrack === null) {
                this.unsupported('videoRendererSetSrcObject', `stream ${streamId} has no video track`, result);
                return;
            }
            rendererState.videoTrack = videoTrack;
            rendererState.renderer.setVideoTrack(videoTrack);
            rendererState.renderer.setScalingMode(0);
            Log.i(TAG, `videoRendererSetSrcObject.done textureId=${textureId}, stream=${streamId}, track=${this.trackIdentifier(videoTrack)}, kind=${videoTrack.kind}, enabled=${videoTrack.enabled}, readyState=${videoTrack.readyState}`);
            result.success(null);
        }
        catch (error) {
            this.fail('videoRendererSetSrcObject', result, error);
        }
    }
    private videoRendererDispose(call: MethodCall, result: MethodResult): void {
        const textureId: number = call.argument('textureId');
        const rendererState: VideoRendererState | undefined = this.renderers.get(textureId);
        if (rendererState !== undefined) {
            rendererState.renderer.setVideoTrack(null);
            rendererState.renderer.release();
            this.textureRegistry.unregisterTexture(textureId);
            this.renderers.delete(textureId);
        }
        result.success(null);
    }
    private registerPeerConnectionEvents(peerConnectionId: string, state: PeerConnectionState): void {
        state.eventChannel = new EventChannel(this.messenger, `FlutterWebRTC/peerConnectionEvent${peerConnectionId}`);
        state.eventChannel.setStreamHandler({
            onListen: (arguments_: Object, events: EventSink): void => {
                state.eventSink = events;
            },
            onCancel: (arguments_: Object): void => {
                state.eventSink = null;
            }
        });
        state.pc.onicecandidate = (event: RTCPeerConnectionIceEvent): void => {
            if (event.candidate === undefined || event.candidate === null || event.candidate.candidate.length === 0) {
                Log.i(TAG, `pc.${peerConnectionId}.onicecandidate.empty`);
                return;
            }
            Log.i(TAG, `pc.${peerConnectionId}.onicecandidate candidateLength=${event.candidate.candidate.length}, sdpMid=${event.candidate.sdpMid}, sdpMLineIndex=${event.candidate.sdpMLineIndex}`);
            const reply = new PeerEventReply('onCandidate');
            reply.candidate = this.candidateToMap(event.candidate);
            state.eventSink?.success(reply);
        };
        state.pc.onicegatheringstatechange = (): void => {
            Log.i(TAG, `pc.${peerConnectionId}.iceGatheringState=${state.pc.iceGatheringState}`);
            const reply = new PeerEventReply('iceGatheringState');
            reply.state = state.pc.iceGatheringState;
            state.eventSink?.success(reply);
        };
        state.pc.oniceconnectionstatechange = (): void => {
            Log.i(TAG, `pc.${peerConnectionId}.iceConnectionState=${state.pc.iceConnectionState}`);
            const reply = new PeerEventReply('iceConnectionState');
            reply.state = state.pc.iceConnectionState;
            state.eventSink?.success(reply);
        };
        state.pc.onconnectionstatechange = (): void => {
            const connectionState = state.pc.connectionState;
            Log.i(TAG, `pc.${peerConnectionId}.connectionState=${connectionState}`);
            const reply = new PeerEventReply('peerConnectionState');
            reply.state = connectionState;
            state.eventSink?.success(reply);
            if (connectionState === 'connected') {
                this.pollRemoteTracks(state, peerConnectionId);
            }
        };
        state.pc.onsignalingstatechange = (): void => {
            Log.i(TAG, `pc.${peerConnectionId}.signalingState=${state.pc.signalingState}`);
            const reply = new PeerEventReply('signalingState');
            reply.state = state.pc.signalingState;
            state.eventSink?.success(reply);
        };
        state.pc.ontrack = (event: RTCTrackEvent): void => {
            const streamMaps = new Array<Object>();
            event.streams.forEach((stream: MediaStream) => streamMaps.push(this.registerStream(stream, peerConnectionId)));
            state.receivers.set(this.receiverId(event.receiver), event.receiver);
            state.transceivers.set(this.transceiverId(event.transceiver), event.transceiver);
            Log.i(TAG, `pc.${peerConnectionId}.ontrack track=${this.trackIdentifier(event.track)}, kind=${event.track.kind}, enabled=${event.track.enabled}, readyState=${event.track.readyState}, streamCount=${event.streams.length}`);
            const reply = new PeerEventReply('onTrack');
            reply.track = this.trackToMap(event.track, true);
            reply.streams = streamMaps;
            reply.receiver = this.receiverToMap(event.receiver);
            reply.transceiver = this.transceiverToMap(event.transceiver);
            state.eventSink?.success(reply);
        };
        state.pc.ondatachannel = (event: RTCDataChannelEvent): void => {
            const flutterId = `${this.nextDataChannelId++}`;
            state.dataChannels.set(flutterId, event.channel);
            this.registerDataChannelEvents(peerConnectionId, flutterId, state, event.channel);
            Log.i(TAG, `pc.${peerConnectionId}.ondatachannel label=${event.channel.label}, id=${event.channel.id ?? -1}, flutterId=${flutterId}`);
            const reply = new PeerEventReply('didOpenDataChannel');
            reply.id = event.channel.id ?? -1;
            reply.label = event.channel.label;
            reply.flutterId = flutterId;
            state.eventSink?.success(reply);
        };
    }
    private registerDataChannelEvents(peerConnectionId: string, flutterId: string, state: PeerConnectionState, channel: RTCDataChannel): void {
        const eventChannel = new EventChannel(this.messenger, `FlutterWebRTC/dataChannelEvent${peerConnectionId}${flutterId}`);
        eventChannel.setStreamHandler({
            onListen: (arguments_: Object, events: EventSink): void => {
                state.dataChannelSinks.set(flutterId, events);
            },
            onCancel: (arguments_: Object): void => {
                state.dataChannelSinks.delete(flutterId);
            }
        });
        state.dataChannelEvents.set(flutterId, eventChannel);
        channel.onopen = (): void => this.dataChannelStateEvent(state, flutterId, 'open');
        channel.onclosing = (): void => this.dataChannelStateEvent(state, flutterId, 'closing');
        channel.onclose = (): void => this.dataChannelStateEvent(state, flutterId, 'closed');
        channel.onerror = (): void => this.dataChannelStateEvent(state, flutterId, 'error');
        channel.onmessage = (event: MessageEvent<Object>): void => {
            const reply = new DataChannelEventReply('dataChannelReceiveMessage');
            const payload: Object = event.data;
            // StandardMessageCodec only serializes Uint8Array, not a raw
            // ArrayBuffer; without this conversion binary replies never reach Dart.
            if (typeof payload === 'string') {
                reply.type = 'text';
                reply.data = payload;
            }
            else if (payload instanceof ArrayBuffer) {
                reply.type = 'binary';
                reply.data = new Uint8Array(payload as ArrayBuffer);
            }
            else if (payload instanceof Uint8Array) {
                reply.type = 'binary';
                reply.data = payload;
            }
            else {
                reply.type = 'binary';
                reply.data = new Uint8Array(payload as ArrayBuffer);
            }
            this.dataChannelEvent(state, flutterId, reply);
        };
    }
    private dataChannelEvent(state: PeerConnectionState, flutterId: string, event: Dict): void {
        state.dataChannelSinks.get(flutterId)?.success(event);
    }
    private dataChannelStateEvent(state: PeerConnectionState, flutterId: string, channelState: string): void {
        const reply = new DataChannelEventReply('dataChannelStateChanged');
        reply.state = channelState;
        this.dataChannelEvent(state, flutterId, reply);
    }
    private registerStream(stream: MediaStream, ownerTag: string): Dict {
        const streamId = this.streamIdentifier(stream);
        this.streams.set(streamId, new StreamState(stream, ownerTag));
        const audioTracks = new Array<Object>();
        const videoTracks = new Array<Object>();
        stream.getAudioTracks().forEach((track: MediaStreamTrack) => audioTracks.push(this.trackToMap(track, ownerTag !== 'local')));
        stream.getVideoTracks().forEach((track: MediaStreamTrack) => videoTracks.push(this.trackToMap(track, ownerTag !== 'local')));
        Log.i(TAG, `registerStream id=${streamId}, owner=${ownerTag}, audioTracks=${audioTracks.length}, videoTracks=${videoTracks.length}`);
        return new StreamReply(streamId, ownerTag, audioTracks, videoTracks);
    }
    private streamIdentifier(stream: MediaStream): string {
        const rawId: string | null | undefined = stream.id;
        if (rawId !== null && rawId !== undefined && rawId.length > 0) {
            return rawId;
        }
        const existing: string | undefined = this.streamIds.get(stream);
        if (existing !== undefined) {
            return existing;
        }
        const generated = `stream-${this.nextStreamId++}`;
        this.streamIds.set(stream, generated);
        return generated;
    }
    private requirePeerConnection(call: MethodCall): PeerConnectionState {
        const peerConnectionId: string = call.argument('peerConnectionId');
        return this.requirePeerConnectionById(peerConnectionId);
    }
    private requirePeerConnectionById(id: string): PeerConnectionState {
        const state: PeerConnectionState | undefined = this.peerConnections.get(id);
        if (state === undefined) {
            throw new Error(`PeerConnection ${id} not found`);
        }
        return state;
    }
    private requireStream(id: string): MediaStream {
        const state: StreamState | undefined = this.streams.get(id);
        if (state === undefined) {
            throw new Error(`MediaStream ${id} not found`);
        }
        return state.stream;
    }
    private requireTrack(id: string): MediaStreamTrack {
        const track: MediaStreamTrack | undefined = this.tracks.get(id);
        if (track === undefined) {
            throw new Error(`MediaStreamTrack ${id} not found`);
        }
        return track;
    }
    private requireDataChannel(state: PeerConnectionState, id: string): RTCDataChannel {
        const channel: RTCDataChannel | undefined = state.dataChannels.get(id);
        if (channel === undefined) {
            throw new Error(`RTCDataChannel ${id} not found`);
        }
        return channel;
    }
    private requireSender(call: MethodCall): RTCRtpSender {
        const rtpSenderId: string = call.argument('rtpSenderId');
        const sender: RTCRtpSender | undefined = this.requirePeerConnection(call).senders.get(rtpSenderId);
        if (sender === undefined) {
            throw new Error('RTCRtpSender not found');
        }
        return sender;
    }
    private requireTransceiver(call: MethodCall): RTCRtpTransceiver {
        const transceiverId: string = call.argument('transceiverId');
        const transceiver: RTCRtpTransceiver | undefined = this.requirePeerConnection(call).transceivers.get(transceiverId);
        if (transceiver === undefined) {
            throw new Error('RTCRtpTransceiver not found');
        }
        return transceiver;
    }
    private trackToMap(track: MediaStreamTrack, remote: boolean): Dict {
        const trackId = this.trackIdentifier(track);
        this.tracks.set(trackId, track);
        return new TrackReply(trackId, trackId, track.kind, track.enabled, track.readyState, remote);
    }
    private trackIdentifier(track: MediaStreamTrack): string {
        const rawId: string | null | undefined = track.id;
        if (rawId !== null && rawId !== undefined && rawId.length > 0) {
            return rawId;
        }
        const existing: string | undefined = this.trackIds.get(track);
        if (existing !== undefined) {
            return existing;
        }
        const generated = `${track.kind || 'media'}-${this.nextTrackId++}`;
        this.trackIds.set(track, generated);
        return generated;
    }
    private deviceToMap(device: MediaDeviceInfo): Dict {
        return new DeviceReply(device.deviceId, device.groupId, device.kind, device.label);
    }
    private emitTextureSize(textureId: number, state: VideoRendererState): void {
        this.textureRegistry.setTextureBufferSize(textureId, state.width, state.height);
        this.textureRegistry.notifyTextureResizing(textureId, state.width, state.height);
        state.eventSink?.success(new TextureEventReply('didTextureChangeVideoSize', textureId, state.width, state.height));
    }
    private emitTextureRotation(textureId: number, state: VideoRendererState): void {
        const rotationReply = new Map<string, Object>();
        rotationReply.set('event', 'didTextureChangeRotation');
        rotationReply.set('id', textureId);
        rotationReply.set('rotation', state.rotation);
        state.eventSink?.success(rotationReply);
    }
    private debugObject(value: Object | null | undefined): string {
        if (value === null) {
            return 'null';
        }
        if (value === undefined) {
            return 'undefined';
        }
        try {
            return JSON.stringify(value);
        }
        catch {
            return `${value}`;
        }
    }
    private descriptionToMap(description: RTCSessionDescriptionInit | RTCSessionDescription | undefined): Dict | null {
        if (description === undefined) {
            return null;
        }
        return new DescriptionReply(description.sdp ?? '', description.type);
    }
    private normalizeSessionDescription(description: Object | undefined): RTCSessionDescriptionInit {
        if (description === undefined || description === null) {
            throw new Error('session description is null');
        }
        const rawType = this.stringValue(this.mapGet(description, 'type'));
        const rawSdp = this.stringValue(this.mapGet(description, 'sdp'));
        if (rawType === undefined || rawType === null) {
            throw new Error(`session description type is null, raw=${this.debugObject(description)}`);
        }
        const type = this.normalizeSdpType(rawType);
        return {
            type: type,
            sdp: rawSdp ?? '',
        } as RTCSessionDescriptionInit;
    }
    private normalizeSdpType(rawType: string): RTCSdpType {
        const type = rawType.toLowerCase();
        switch (type) {
            case 'offer':
                return 'offer';
            case 'answer':
                return 'answer';
            case 'pranswer':
                return 'pranswer';
            case 'rollback':
                return 'rollback';
            default:
                throw new Error(`unsupported session description type: ${type}`);
        }
    }
    private normalizeIceCandidate(raw: Object | null | undefined): RTCIceCandidateInit | null {
        if (raw === null || raw === undefined) {
            return null;
        }
        const candidate = this.stringValue(this.mapGet(raw, 'candidate')) ?? '';
        if (candidate.length === 0) {
            return null;
        }
        const sdpMid = this.stringValue(this.mapGet(raw, 'sdpMid')) ?? '';
        const sdpMLineIndex = this.numberValue(this.mapGet(raw, 'sdpMLineIndex')) ?? 0;
        return {
            candidate: candidate,
            sdpMid: sdpMid,
            sdpMLineIndex: sdpMLineIndex,
        } as RTCIceCandidateInit;
    }
    private candidateToMap(candidate: RTCIceCandidate): Dict {
        return new CandidateReply(candidate.candidate, candidate.sdpMid ?? '', candidate.sdpMLineIndex ?? 0);
    }
    private senderId(sender: RTCRtpSender): string {
        const track: MediaStreamTrack | null | undefined = sender.track;
        return sender.id ?? `sender-${track === null || track === undefined ? this.nextDataChannelId++ : this.trackIdentifier(track)}`;
    }
    private receiverId(receiver: RTCRtpReceiver): string {
        return receiver.id ?? `receiver-${this.trackIdentifier(receiver.track)}`;
    }
    private transceiverId(transceiver: RTCRtpTransceiver): string {
        return transceiver.mid ?? `transceiver-${this.senderId(transceiver.sender)}-${this.receiverId(transceiver.receiver)}`;
    }
    private senderToMap(sender: RTCRtpSender): Dict {
        const track: MediaStreamTrack | null | undefined = sender.track;
        return new SenderReply(this.senderId(sender), track === null || track === undefined ? null : this.trackIdentifier(track), track === null || track === undefined ? null : track.kind);
    }
    private receiverToMap(receiver: RTCRtpReceiver): Dict {
        return new ReceiverReply(this.receiverId(receiver), receiver.track.id, receiver.track.kind);
    }
    private transceiverToMap(transceiver: RTCRtpTransceiver): Dict {
        return new TransceiverReply(this.transceiverId(transceiver), transceiver.mid, transceiver.direction, transceiver.currentDirection, this.senderToMap(transceiver.sender), this.receiverToMap(transceiver.receiver));
    }
    private sdpAttrStr(sdp: string, key: string): string | null {
        const marker = `\na=${key}:`;
        const start = sdp.indexOf(marker);
        if (start < 0) {
            return null;
        }
        const valStart = start + marker.length;
        const end = sdp.indexOf('\n', valStart);
        return end >= 0 ? sdp.substring(valStart, end) : sdp.substring(valStart);
    }
    private unsupported(method: string, message: string, result: MethodResult): void {
        result.error(UNSUPPORTED_CODE, `${method}: ${message}`, null);
    }
    private fail(method: string, result: MethodResult, error?: Object): void {
        const details = error instanceof Error ? `: ${error.message}` : '';
        Log.e(TAG, `${method}.failed error=${this.debugObject(error)}`);
        result.error(UNAVAILABLE_CODE, `${method} failed${details}`, null);
    }
    /**
     * Workaround: @ohos/webrtc v1.0.2 does not reliably fire the ontrack
     * callback on RTCPeerConnection. After connection becomes 'connected'
     * we poll for remote receiver tracks. Retries up to 3 times
     * since tracks may arrive slightly after the state change.
     */
    private pollRemoteTracks(state: PeerConnectionState, peerConnectionId: string): void {
        try {
            const transceivers = state.pc.getTransceivers();
            for (const transceiver of transceivers) {
                const receiver = transceiver.receiver;
                const track = receiver.track;
                if (track === undefined || track === null) {
                    continue;
                }
                const receiverId = this.receiverId(receiver);
                if (state.receivers.has(receiverId)) {
                    continue; // already processed
                }
                state.receivers.set(receiverId, receiver);
                state.transceivers.set(this.transceiverId(transceiver), transceiver);
                // Create a MediaStream to wrap the remote track.
                const streamTracks = new Array<MediaStreamTrack>();
                streamTracks.push(track);
                const stream = new webrtc.MediaStream(streamTracks);
                const streamMaps = new Array<Object>();
                streamMaps.push(this.registerStream(stream, peerConnectionId));
                Log.i(TAG, `pollRemoteTracks.ontrack trackId=${this.trackIdentifier(track)}, kind=${track.kind}, enabled=${track.enabled}`);
                const reply = new PeerEventReply('onTrack');
                reply.track = this.trackToMap(track, true);
                reply.streams = streamMaps;
                reply.receiver = this.receiverToMap(receiver);
                reply.transceiver = this.transceiverToMap(transceiver);
                state.eventSink?.success(reply);
            }
        }
        catch (error) {
            Log.e(TAG, `pollRemoteTracks.failed error=${this.debugObject(error)}`);
        }
    }
}
