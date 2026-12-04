/// Paste the two values from your Firebase project here:
/// Firebase console, then Project settings (the gear), then General.
///   Project ID:   shown under "Project ID"
///   Web API Key:  shown under "Web API Key"
/// While these still say PASTE, the app works normally and simply shows that
/// cloud backup is not set up yet.
const String kFirebaseProjectId = 'kadiri-biz';
const String kFirebaseApiKey = 'AIzaSyBVQEIWigTmXRssqhA7tFk7-TLCorWv1JQ';

bool get firebaseConfigured =>
    !kFirebaseProjectId.startsWith('PASTE') && !kFirebaseApiKey.startsWith('PASTE');
