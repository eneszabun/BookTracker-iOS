import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import {
  collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where, writeBatch,
} from "firebase/firestore";

let environment;
const connections = {};
const db = (uid) => (connections[uid] ??= environment.authenticatedContext(uid).firestore());
const library = { reading: [], wantToRead: [], read: [], readCount: 0, wantToReadCount: 0 };
const profile = (username, extra = {}) => ({ username, displayName: username, sharesLibrary: true, ...extra });

const saveProfile = (uid, username, { previous, ...extra } = {}) => {
  const batch = writeBatch(db(uid));
  if (previous !== username) batch.set(doc(db(uid), `usernames/${username}`), { uid });
  batch.set(doc(db(uid), `profiles/${uid}`), profile(username, extra));
  if (previous && previous !== username) batch.delete(doc(db(uid), `usernames/${previous}`));
  return batch.commit();
};
const request = (from, to, overrides = {}) => {
  const members = [from, to].sort();
  return setDoc(doc(db(from), `friendships/${members.join("_")}`), {
    members, requestedBy: from, status: "pending", createdAt: serverTimestamp(), ...overrides,
  });
};
const befriend = async () => {
  await assertSucceeds(request("ayse", "mehmet"));
  await assertSucceeds(updateDoc(doc(db("mehmet"), "friendships/ayse_mehmet"), { status: "accepted" }));
};

before(async () => {
  environment = await initializeTestEnvironment({
    projectId: "demo-booktracker-social",
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
  });
});

beforeEach(async () => {
  await environment.clearFirestore();
  for (const uid of ["ayse", "mehmet", "zeynep"]) {
    await assertSucceeds(saveProfile(uid, uid));
    await assertSucceeds(setDoc(doc(db(uid), `sharedLibraries/${uid}`), library));
  }
});

after(() => environment.cleanup());

test("kullanıcı adı benzersizdir ve değiştirilebilir", async () => {
  await assertFails(saveProfile("mehmet", "ayse", { previous: "mehmet" }));
  await assertFails(setDoc(doc(db("mehmet"), "profiles/mehmet"), profile("ayse")));
  await assertFails(setDoc(doc(db("mehmet"), "usernames/yedek"), { uid: "mehmet" }));
  await assertFails(deleteDoc(doc(db("mehmet"), "usernames/ayse")));
  await assertFails(deleteDoc(doc(db("ayse"), "usernames/ayse")));
  await assertSucceeds(saveProfile("ayse", "ayse_k", { previous: "ayse" }));
  await assertSucceeds(saveProfile("mehmet", "ayse", { previous: "mehmet" }));
});

test("geçersiz profil kaydedilemez", async () => {
  for (const name of ["ab", "Ayse", "ayşe", "a b c", "x".repeat(21)]) await assertFails(saveProfile("yeni", name));
  const options = { previous: "ayse" };
  await assertFails(saveProfile("ayse", "ayse", { ...options, displayName: "" }));
  await assertFails(saveProfile("ayse", "ayse", { ...options, photoURL: "http://x.y/z" }));
  await assertFails(saveProfile("ayse", "ayse", { ...options, email: "a@b.c" }));
  await assertSucceeds(saveProfile("ayse", "ayse", { ...options, photoURL: "https://x.y/z" }));
  await assertFails(saveProfile("mehmet", "baska", { previous: "ayse" }));
});

test("profiller tek tek okunur ama listelenemez", async () => {
  await assertSucceeds(getDoc(doc(db("mehmet"), "profiles/ayse")));
  await assertSucceeds(getDoc(doc(db("mehmet"), "usernames/ayse")));
  for (const name of ["profiles", "usernames", "friendships", "sharedLibraries"]) {
    await assertFails(getDocs(collection(db("mehmet"), name)));
  }
  const guest = environment.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(guest, "profiles/ayse")));
  await assertFails(getDoc(doc(guest, "usernames/ayse")));
  await assertFails(getDoc(doc(guest, "sharedLibraries/ayse")));
});

test("kütüphane yalnızca kabul edilmiş arkadaşa açılır, kitap kayıtları kapalı kalır", async () => {
  const shared = doc(db("mehmet"), "sharedLibraries/ayse");
  await assertFails(getDoc(shared));
  await assertSucceeds(request("ayse", "mehmet"));
  await assertFails(getDoc(shared));
  await assertSucceeds(updateDoc(doc(db("mehmet"), "friendships/ayse_mehmet"), { status: "accepted" }));
  await assertSucceeds(getDoc(shared));
  await assertSucceeds(getDoc(doc(db("ayse"), "sharedLibraries/mehmet")));
  await assertFails(getDoc(doc(db("zeynep"), "sharedLibraries/ayse")));
  await assertFails(setDoc(shared, library));
  await assertFails(getDocs(collection(db("mehmet"), "users/ayse/books")));

  await assertSucceeds(deleteDoc(doc(db("ayse"), "friendships/ayse_mehmet")));
  await assertFails(getDoc(shared));
});

test("istek gönderen kendi isteğini kabul edemez, sahte istek oluşturulamaz", async () => {
  await assertFails(request("ayse", "mehmet", { status: "accepted" }));
  await assertFails(request("ayse", "mehmet", { requestedBy: "mehmet" }));
  await assertFails(request("ayse", "profilsiz"));
  await assertFails(request("ayse", "ayse"));
  await assertFails(setDoc(doc(db("zeynep"), "friendships/ayse_mehmet"), {
    members: ["ayse", "mehmet"], requestedBy: "zeynep", status: "pending", createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(db("ayse"), "friendships/mehmet_ayse"), {
    members: ["mehmet", "ayse"], requestedBy: "ayse", status: "pending", createdAt: serverTimestamp(),
  }));
  await assertSucceeds(request("ayse", "mehmet"));
  const ref = doc(db("ayse"), "friendships/ayse_mehmet");
  await assertFails(updateDoc(ref, { status: "accepted" }));
  await assertFails(updateDoc(ref, { requestedBy: "mehmet" }));
  await assertFails(updateDoc(doc(db("zeynep"), "friendships/ayse_mehmet"), { status: "accepted" }));
  await assertFails(updateDoc(doc(db("mehmet"), "friendships/ayse_mehmet"), { status: "accepted", members: ["mehmet", "zeynep"] }));
});

test("kullanıcı yalnızca kendi ilişkilerini sorgular", async () => {
  await befriend();
  const mine = (uid, target) => getDocs(query(collection(db(uid), "friendships"), where("members", "array-contains", target)));
  await assertSucceeds(mine("ayse", "ayse"));
  await assertFails(mine("zeynep", "ayse"));
});

test("engellenen kişi kütüphaneyi göremez, engeli kaldıramaz ve yeni istek gönderemez", async () => {
  await befriend();
  await assertFails(updateDoc(doc(db("ayse"), "friendships/ayse_mehmet"), { status: "blocked", blockedBy: "mehmet" }));
  await assertSucceeds(updateDoc(doc(db("ayse"), "friendships/ayse_mehmet"), { status: "blocked", blockedBy: "ayse" }));
  await assertFails(getDoc(doc(db("mehmet"), "sharedLibraries/ayse")));
  await assertFails(deleteDoc(doc(db("mehmet"), "friendships/ayse_mehmet")));
  await assertFails(updateDoc(doc(db("mehmet"), "friendships/ayse_mehmet"), { status: "accepted" }));
  await assertFails(request("mehmet", "ayse"));
  await assertSucceeds(deleteDoc(doc(db("ayse"), "friendships/ayse_mehmet")));
});

test("paylaşımı kapatan kullanıcı kütüphane yayımlayamaz, hesabını bütünüyle silebilir", async () => {
  await assertSucceeds(saveProfile("ayse", "ayse", { previous: "ayse", sharesLibrary: false }));
  await assertSucceeds(deleteDoc(doc(db("ayse"), "sharedLibraries/ayse")));
  await assertFails(setDoc(doc(db("ayse"), "sharedLibraries/ayse"), library));

  const deleteAll = () => {
    const batch = writeBatch(db("ayse"));
    for (const path of ["sharedLibraries/ayse", "profiles/ayse", "usernames/ayse"]) batch.delete(doc(db("ayse"), path));
    return batch.commit();
  };
  await assertSucceeds(deleteAll());
  // Yanıtı kaybolan istek yeniden gönderilir
  await assertSucceeds(deleteAll());
  await assertSucceeds(saveProfile("yeni", "ayse"));
  await assertFails(deleteAll());
});

test("arkadaşlık silme isteği yinelenebilir, başkası ilişkinin varlığını yoklayamaz", async () => {
  const remove = (uid) => deleteDoc(doc(db(uid), "friendships/ayse_mehmet"));
  await befriend();
  await assertFails(remove("zeynep"));
  await assertSucceeds(remove("ayse"));
  await assertSucceeds(remove("ayse"));
  await assertFails(remove("zeynep"));
});
