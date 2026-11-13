import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import { GoogleGenerativeAI } from '@google/generative-ai';

dotenv.config();

const app = express();
const port = 3001;

app.use(cors());
app.use(express.json());

const genAI = new GoogleGenerativeAI(process.env.GEMINI_API_KEY);

app.post('/api/generate-ticker', async (req, res) => {
  try {
    const { summary, metric } = req.body;
    if (!summary || !metric) {
      return res.status(400).json({ error: 'Missing summary or metric' });
    }

    const model = genAI.getGenerativeModel({
      model: "gemini-2.5-flash",
      generationConfig: {
        responseMimeType: "application/json",
      }
    });

    const prompt = `You are a data analyst expert for the DAOPTOS system. Your task is to read the 'Proposal Summary' and 'Success Metric' below, then generate a 'Ticker' (3-5 uppercase characters max, no special chars) representing the main topic. Also provide a 'Category' string. Returns only valid JSON in this exact structure: {"ticker": "MKTFB", "category": "Marketing"}\n\nInput:\nSummary: "${summary}"\nMetric: "${metric}"`;

    const result = await model.generateContent(prompt);
    const responseText = result.response.text();
    let json;
    try {
      json = JSON.parse(responseText);
    } catch (err) {
      console.error("Failed to parse JSON:", responseText);
      // Fallback
      json = { ticker: "PROP", category: "General" };
    }

    // Ensure ticker doesn't exceed 5 chars and is uppercase
    if (json.ticker) {
      json.ticker = json.ticker.replace(/[^A-Za-z0-9]/g, '').slice(0, 5).toUpperCase();
    } else {
      json.ticker = "PROP";
    }

    res.json(json);
  } catch (error) {
    console.error('Gemini API Error:', error.message);
    res.json({ ticker: "PROP", category: "General (Fallback)" });
  }
});

app.listen(port, () => {
  console.log(`Backend Swarm API running at http://localhost:${port}`);
});
