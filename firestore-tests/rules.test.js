import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import { Timestamp, collection, deleteDoc, doc, getDoc, getDocs, setDoc, updateDoc, writeBatch } from "firebase/firestore";

const lists = ["books", "wantToRead", "currentlyReading", "abandoned"];
let environment;

before(async () => {
  environment = await initializeTestEnvironment({
    projectId: "demo-booktracker",
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
  });
});

beforeEach(async () => {
  await environment.clearFirestore();
  await environment.withSecurityRulesDisabled(async (context) => {
    for (const list of lists) await setDoc(doc(context.firestore(), `users/ayse/${list}/kitap`), { title: "Huzur" });
  });
});

after(() => environment.cleanup());

test("kullanıcı kendi listelerini okur, yazar ve siler", async () => {
  const db = environment.authenticatedContext("ayse").firestore();
  for (const list of lists) {
    await assertSucceeds(getDocs(collection(db, `users/ayse/${list}`)));
    await assertSucceeds(setDoc(doc(db, `users/ayse/${list}/yeni`), { title: "Dune" }));
    await assertSucceeds(deleteDoc(doc(db, `users/ayse/${list}/kitap`)));
  }
  await assertSucceeds(deleteDoc(doc(db, "users/ayse")));
});

for (const [name, context] of [
  ["başka kullanıcı", () => environment.authenticatedContext("mehmet")],
  ["oturumsuz istek", () => environment.unauthenticatedContext()],
]) {
  test(`${name} hiçbir listeye erişemez`, async () => {
    const db = context().firestore();
    await assertFails(getDoc(doc(db, "users/ayse")));
    for (const list of lists) {
      await assertFails(getDocs(collection(db, `users/ayse/${list}`)));
      await assertFails(getDoc(doc(db, `users/ayse/${list}/kitap`)));
      await assertFails(setDoc(doc(db, `users/ayse/${list}/kitap`), { title: "x" }));
      await assertFails(deleteDoc(doc(db, `users/ayse/${list}/kitap`)));
    }
  });
}

test("users dışındaki yollar kapalıdır", async () => {
  const db = environment.authenticatedContext("ayse").firestore();
  await assertFails(getDocs(collection(db, "users")));
  await assertFails(setDoc(doc(db, "genel/kayit"), { a: 1 }));
});

// TestFlight'taki 4. derlemenin yazdığı bütün alanlar
const fullBook = {
  id: "/works/OL1W", firestoreId: "_works_OL1W", title: "Huzur", authors: ["Tanpınar"], description: "", language: "tr",
  publishedDate: "1949", averageRating: 4.5, pageCount: 391, publisher: "YKY", categories: ["Roman"], isbn: "978",
  imageLinks: { thumbnail: "https://x/y.jpg" }, industryIdentifiers: [{ type: "ISBN_13", identifier: "978" }],
  userRating: 5, userReview: "Güzel", ratingsAverage: 4, firstPublishYear: 1949, editionCount: 3, authorKey: "OL1A",
  openLibraryWorkKey: "/works/OL1W", readingStatus: "read", currentPage: 391, readDate: Timestamp.now(),
  startedReadingDate: Timestamp.now(), readingEntries: [{ id: "e", date: Timestamp.now(), pagesRead: 3, note: "n" }],
};
const newFields = {
  startPage: 10, pastReadings: [{ id: "p" }], unit: "minutes", durationMinutes: 600, addedDate: Timestamp.now(),
  tags: ["ödünç"], isHidden: true, queueOrder: 1.5,
};

test("eski ve yeni sürümün kitapları yazılır, bozuk veri reddedilir", async () => {
  const db = environment.authenticatedContext("ayse").firestore();
  const ref = doc(db, "users/ayse/books/b");
  await assertSucceeds(setDoc(ref, fullBook));
  await assertSucceeds(setDoc(ref, { ...fullBook, ...newFields }));
  await assertSucceeds(updateDoc(ref, { userRating: 3 }));
  for (const bad of [
    { userRating: 999 }, { userRating: -1 }, { title: 5 }, { title: "" }, { pageCount: "çok" }, { tags: "x" },
    { readDate: "dün" }, { rolü: "admin" }, { userReview: "x".repeat(100001) }, { imageLinks: { a: "x" } }, { isHidden: "evet" },
  ]) {
    await assertFails(setDoc(ref, { ...fullBook, ...bad }));
    await assertFails(updateDoc(ref, bad));
  }
  await assertFails(setDoc(doc(db, "users/ayse/baska/b"), fullBook));
  await assertFails(setDoc(doc(db, "users/ayse/books/b/alt/c"), fullBook));
});

test("toplu içe aktarma sınırı kadar kitap tek seferde yazılır", async () => {
  const db = environment.authenticatedContext("ayse").firestore();
  const batch = writeBatch(db);
  for (let index = 0; index < 400; index += 1) batch.set(doc(db, `users/ayse/books/k${index}`), { ...fullBook, ...newFields });
  await assertSucceeds(batch.commit());
});

test("hedefler yalnızca sahibine açıktır", async () => {
  const goals = { 2026: { kind: "pages", target: 5000 } };
  const db = environment.authenticatedContext("ayse").firestore();
  await assertSucceeds(setDoc(doc(db, "users/ayse"), { goals }, { merge: true }));
  await assertFails(setDoc(doc(db, "users/ayse"), { goals: "x" }));
  await assertFails(setDoc(doc(db, "users/ayse"), { goals, rol: "admin" }));
  await assertFails(getDoc(doc(environment.authenticatedContext("mehmet").firestore(), "users/ayse")));
});
