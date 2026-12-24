import { deleteUser, EmailAuthProvider, reauthenticateWithCredential, type User } from 'firebase/auth';
import {
  collection, deleteDoc, doc, getDocs, limit, query, where,
  type Firestore, type Query,
} from 'firebase/firestore';

/** True while an account is being deleted, so its profile is not re-created. */
export const deletion = { active: false };

async function removeAll(q: Query) {
  for (;;) {
    const snap = await getDocs(query(q, limit(100)));
    if (snap.empty) return;
    await Promise.all(snap.docs.map((d) => deleteDoc(d.ref)));
  }
}

/** Deletes the user's cloud data, then the login itself. Needs the password again. */
export async function deleteAccount(db: Firestore, user: User, password: string) {
  await reauthenticateWithCredential(user, EmailAuthProvider.credential(user.email ?? '', password));
  deletion.active = true;
  try {
    for (const name of ['jobs', 'fields', 'devices']) {
      await removeAll(query(collection(db, name), where('ownerUid', '==', user.uid)));
    }
    await removeAll(query(collection(db, 'users', user.uid, 'offlineRecords')));
    await deleteDoc(doc(db, 'users', user.uid));
    await deleteUser(user);
  } finally {
    deletion.active = false;
  }
}
