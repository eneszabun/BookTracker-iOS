import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import {
  collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp, setDoc, Timestamp, updateDoc, where, writeBatch,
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
  await assertSucceeds(saveProfile("ayse", "ayse", { ...options, photoURL: "https://lh3.googleusercontent.com/a/b=s96-c" }));
  for (const photoURL of ["https://x.y/z", "https://googleusercontent.com.x.y/z", "https://x.y/lh3.googleusercontent.com/"]) {
    await assertFails(saveProfile("ayse", "ayse", { ...options, photoURL }));
  }
  for (const displayName of ["BookTracker Destek", "Admin", "DESTEK", "Fuck"]) {
    await assertFails(saveProfile("ayse", "ayse", { ...options, displayName }));
  }
  await assertSucceeds(saveProfile("ayse", "ayse", { ...options, displayName: "Badminton Desteksiz" }));
  await assertFails(saveProfile("yeni", "admin_1"));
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

test("reddedilen istek hemen yinelenemez, reddeden taraf istek gönderebilir", async () => {
  const ref = (uid) => doc(db(uid), "friendships/ayse_mehmet");
  const decline = (uid) => updateDoc(ref(uid), { status: "declined", declinedAt: serverTimestamp() });
  await assertSucceeds(request("ayse", "mehmet"));
  await assertFails(decline("ayse"));
  await assertSucceeds(decline("mehmet"));
  await assertFails(request("ayse", "mehmet"));
  await assertFails(deleteDoc(ref("ayse")));
  await assertFails(updateDoc(ref("ayse"), { status: "accepted" }));
  await assertFails(updateDoc(ref("ayse"), { status: "blocked", blockedBy: "ayse" }));
  await assertFails(getDoc(doc(db("ayse"), "sharedLibraries/mehmet")));
  await environment.withSecurityRulesDisabled((context) => updateDoc(
    doc(context.firestore(), "friendships/ayse_mehmet"), { declinedAt: Timestamp.fromMillis(Date.now() - 31 * 864e5) },
  ));
  await assertSucceeds(request("ayse", "mehmet"));
  await assertSucceeds(decline("mehmet"));
  await assertSucceeds(request("mehmet", "ayse"));
});

test("şikâyet bir kez yazılır ve kimse okuyamaz", async () => {
  const report = (from, to, extra = {}) => setDoc(doc(db(from), `reports/${from}_${to}`), {
    reporter: from, reported: to, reason: "name", username: to, displayName: to, createdAt: serverTimestamp(), ...extra,
  });
  await assertFails(report("ayse", "mehmet", { reason: "x" }));
  await assertFails(report("ayse", "mehmet", { reporter: "zeynep" }));
  await assertFails(report("ayse", "profilsiz"));
  await assertSucceeds(report("ayse", "mehmet"));
  await assertFails(report("ayse", "mehmet"));
  await assertFails(getDoc(doc(db("ayse"), "reports/ayse_mehmet")));
  await assertFails(getDoc(doc(db("mehmet"), "reports/ayse_mehmet")));
});

test("uzun kütüphane parçalara bölünür, paylaşım kapanınca parçalar da kapanır", async () => {
  const books = Array.from({ length: 100 }, (_, index) => ({ id: String(index), title: "x".repeat(200) }));
  const batch = writeBatch(db("ayse"));
  batch.set(doc(db("ayse"), "sharedLibraries/ayse"), library);
  for (let index = 0; index < 40; index += 1) batch.set(doc(db("ayse"), `sharedLibraries/ayse/parts/read-${index}`), { books });
  await assertSucceeds(batch.commit());

  const parts = (uid) => getDocs(collection(db(uid), "sharedLibraries/ayse/parts"));
  await assertFails(parts("mehmet"));
  await befriend();
  await assertSucceeds(parts("mehmet"));
  await assertFails(parts("zeynep"));
  await assertFails(setDoc(doc(db("ayse"), "sharedLibraries/ayse/parts/read-1"), { books: [...books, {}] }));
  await assertFails(setDoc(doc(db("ayse"), "sharedLibraries/ayse/parts/baska"), { books }));
  await assertFails(setDoc(doc(db("ayse"), "sharedLibraries/ayse"), { ...library, readCount: "x" }));
  await assertSucceeds(deleteDoc(doc(db("ayse"), "sharedLibraries/ayse")));
  await assertFails(parts("mehmet"));
});

test("birlikte okuma yalnızca iki arkadaşa açıktır", async () => {
  const ref = (uid) => doc(db(uid), "buddyReads/b1");
  const start = (uid, extra = {}) => setDoc(ref(uid), {
    members: ["ayse", "mehmet"], createdBy: uid, status: "pending", book: { id: "1", title: "Huzur" },
    progress: { [uid]: 10 }, createdAt: serverTimestamp(), ...extra,
  });
  const note = (uid, id, extra = {}) => setDoc(doc(db(uid), `buddyReads/b1/notes/${id}`), {
    author: uid, text: "not", percent: 5, createdAt: serverTimestamp(), ...extra,
  });
  await assertFails(start("ayse"));
  await befriend();
  await assertFails(start("ayse", { status: "active" }));
  await assertFails(start("ayse", { book: { id: "1", title: "x".repeat(2001) } }));
  await assertSucceeds(start("ayse"));
  await assertFails(note("ayse", "n0"));
  await assertFails(updateDoc(ref("ayse"), { status: "active" }));
  await assertFails(getDoc(ref("zeynep")));
  await assertFails(updateDoc(ref("mehmet"), { status: "active", "progress.ayse": 90, "progress.mehmet": 0 }));
  await assertSucceeds(updateDoc(ref("mehmet"), { status: "active", "progress.mehmet": 0 }));
  await assertSucceeds(updateDoc(ref("ayse"), { "progress.ayse": 30 }));
  await assertFails(updateDoc(ref("ayse"), { "progress.ayse": 300 }));
  await assertSucceeds(note("ayse", "n1"));
  await assertFails(note("ayse", "n2", { author: "mehmet" }));
  await assertFails(note("ayse", "n3", { text: "x".repeat(2001) }));
  await assertFails(note("zeynep", "n4"));
  await assertSucceeds(getDocs(collection(db("mehmet"), "buddyReads/b1/notes")));
  await assertFails(getDocs(collection(db("zeynep"), "buddyReads/b1/notes")));
  const mine = (uid) => getDocs(query(collection(db(uid), "buddyReads"), where("members", "array-contains", uid)));
  await assertSucceeds(mine("ayse"));

  await assertSucceeds(updateDoc(doc(db("ayse"), "friendships/ayse_mehmet"), { status: "blocked", blockedBy: "ayse" }));
  await assertFails(getDocs(collection(db("mehmet"), "buddyReads/b1/notes")));
  await assertFails(updateDoc(ref("mehmet"), { "progress.mehmet": 40 }));
  const batch = writeBatch(db("mehmet"));
  batch.delete(doc(db("mehmet"), "buddyReads/b1/notes/n1"));
  batch.delete(ref("mehmet"));
  await assertSucceeds(batch.commit());
});
