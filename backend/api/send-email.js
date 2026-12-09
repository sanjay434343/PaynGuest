const nodemailer = require('nodemailer');
const { dispatch } = require('../lib/dispatch_service');

const transporter = nodemailer.createTransport({
  host: process.env.SMTP_HOST || 'smtp.gmail.com',
  port: Number(process.env.SMTP_PORT || 465),
  secure: Number(process.env.SMTP_PORT || 465) === 465,
  auth: {
    user: process.env.SMTP_USER,
    pass: process.env.SMTP_PASS,
  },
});

module.exports = async (req, res) => {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  try {
    const { to, subject, html, text } = req.body || {};
    if (!to || !subject || (!html && !text)) {
      return res
        .status(400)
        .json({ error: 'to, subject, and html/text are required' });
    }

    const out = await dispatch({
      req,
      channel: 'smtp',
      dedupKey: { to, subject, html, text },
      task: async () => {
        const info = await transporter.sendMail({
          from: `"PaynGuest" <${process.env.SMTP_USER}>`,
          to,
          subject,
          text,
          html,
        });
        return { messageId: info.messageId };
      },
    });

    return res.status(out.status).json(out.body);
  } catch (err) {
    console.error('SMTP error:', err);
    return res.status(500).json({ error: err.message });
  }
};
