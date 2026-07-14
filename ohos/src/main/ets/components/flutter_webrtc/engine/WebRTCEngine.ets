import type { MethodCall, MethodResult } from '@ohos/flutter_ohos';

export interface WebRTCEngine {
  handle(call: MethodCall, result: MethodResult): boolean;
  dispose(): void;
}
