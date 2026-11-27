import { Client, Databases, Query } from 'node-appwrite';

// 管理パスワードは settings コレクション(id: admin)の password 属性に保存。
// ブラウザ(index.html)からは読めず、このFunctionだけがAPIキーで読み取ります。
export default async ({ req, res }) => {
  const db = new Databases(
    new Client()
      .setEndpoint(process.env.APPWRITE_FUNCTION_API_ENDPOINT)
      .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
      .setKey(req.headers['x-appwrite-key'])
  );
  const D = process.env.DB_ID;
  const b = typeof req.body === 'string' ? JSON.parse(req.body || '{}') : (req.body || {});

  const cfg = await db.getDocument(D, 'settings', 'admin');
  if (!b.password || b.password !== cfg.password) return res.json({ ok: false }, 401);

  switch (b.action) {
    case 'verify':
      break;
    case 'pin':
      await db.updateDocument(D, 'comments', b.id, { pinned: !!b.value });
      break;
    case 'delete': {
      const kids = await db.listDocuments(D, 'comments', [Query.equal('parentId', b.id), Query.limit(100)]);
      for (const k of kids.documents) await db.deleteDocument(D, 'comments', k.$id);
      await db.deleteDocument(D, 'comments', b.id);
      break;
    }
    case 'announce':
      await db.createDocument(D, 'announcements', 'unique()', { title: String(b.title).slice(0, 100), body: String(b.body).slice(0, 2000) });
      break;
    case 'delAnnounce':
      await db.deleteDocument(D, 'announcements', b.id);
      break;
    default:
      return res.json({ ok: false }, 400);
  }
  return res.json({ ok: true });
};
