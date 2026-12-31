import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import { collection, deleteDoc, doc, getDoc, getDocs, setDoc } from "firebase/firestore";

const lists = ["books", "wantToRead", "currentlyReading"];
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
