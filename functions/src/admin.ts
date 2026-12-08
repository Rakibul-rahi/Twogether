import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { getStorage } from "firebase-admin/storage";
import { setGlobalOptions } from "firebase-functions/v2";

// Runs before any function is defined (every module imports this file first).
// Same region as Firestore and Storage (us-east1: close to US + Europe, free Storage tier).
// Keep in sync with `functionsRegion` in lib/core/firebase/firebase_providers.dart.
export const REGION = "us-east1";
setGlobalOptions({ region: REGION, maxInstances: 10 });

initializeApp();

export const db = getFirestore();
export const messaging = getMessaging();
export const storage = getStorage();
