import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { getStorage } from "firebase-admin/storage";
import { setGlobalOptions } from "firebase-functions/v2";

// Runs before any function is defined (every module imports this file first).
// Pick the region closest to most of your users.
setGlobalOptions({ region: "us-central1", maxInstances: 10 });

initializeApp();

export const db = getFirestore();
export const messaging = getMessaging();
export const storage = getStorage();
