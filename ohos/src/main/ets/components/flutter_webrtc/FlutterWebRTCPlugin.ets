import { EventChannel, Log, MethodChannel } from '@ohos/flutter_ohos';
import type { AbilityAware, AbilityPluginBinding, BinaryMessenger, EventSink, FlutterPlugin, FlutterPluginBinding, TextureRegistry } from '@ohos/flutter_ohos';
import type common from '@ohos.app.ability.common';
import FlutterWebRTCMethodHandler from './FlutterWebRTCMethodHandler';
import type { WebRTCEngine } from './engine/WebRTCEngine';
import NativeWebRTCEngine from './engine/NativeWebRTCEngine';
const TAG = 'FlutterWebRTCPlugin';
const METHOD_CHANNEL = 'FlutterWebRTC.Method';
const EVENT_CHANNEL = 'FlutterWebRTC.Event';
export default class FlutterWebRTCPlugin implements FlutterPlugin, AbilityAware {
    private methodChannel: MethodChannel | null = null;
    private eventChannel: EventChannel | null = null;
    private methodHandler: FlutterWebRTCMethodHandler | null = null;
    private engine: WebRTCEngine | null = null;
    private abilityContext: common.Context | null = null;
    getUniqueClassName(): string {
        return 'FlutterWebRTCPlugin';
    }
    onAttachedToEngine(binding: FlutterPluginBinding): void {
        this.attach(binding.getBinaryMessenger(), binding.getTextureRegistry());
    }
    onAttachedToAbility(binding: AbilityPluginBinding): void {
        this.abilityContext = binding.getAbility().context;
        if (this.engine instanceof NativeWebRTCEngine) {
            this.engine.setAbilityContext(this.abilityContext);
        }
    }
    onDetachedFromAbility(): void {
        this.abilityContext = null;
        if (this.engine instanceof NativeWebRTCEngine) {
            this.engine.setAbilityContext(null);
        }
    }
    onDetachedFromEngine(binding: FlutterPluginBinding): void {
        this.engine?.dispose();
        this.methodChannel?.setMethodCallHandler(null);
        this.eventChannel = null;
        this.methodChannel = null;
        this.methodHandler = null;
        this.engine = null;
        this.abilityContext = null;
    }
    private attach(messenger: BinaryMessenger, textureRegistry: TextureRegistry): void {
        this.engine = new NativeWebRTCEngine(messenger, textureRegistry, this.abilityContext);
        this.methodHandler = new FlutterWebRTCMethodHandler(this.engine);
        this.methodChannel = new MethodChannel(messenger, METHOD_CHANNEL);
        this.methodChannel.setMethodCallHandler(this.methodHandler);
        this.eventChannel = new EventChannel(messenger, EVENT_CHANNEL);
        this.eventChannel.setStreamHandler({
            onListen: (arguments_: Object, events: EventSink): void => {
            },
            onCancel: (arguments_: Object): void => {
            }
        });
        Log.i(TAG, 'OHOS adapter attached');
    }
}
