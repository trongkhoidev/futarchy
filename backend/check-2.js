import { GoogleGenerativeAI } from '@google/generative-ai';
import dotenv from 'dotenv';
dotenv.config();

const genAI = new GoogleGenerativeAI(process.env.GEMINI_API_KEY);

async function check() {
  try {
    console.log("Testing gemini-2.0-flash-exp...");
    const model = genAI.getGenerativeModel({ model: "gemini-2.0-flash-exp" });
    const result = await model.generateContent("hello");
    console.log("Success with gemini-2.0-flash-exp:", result.response.text());
  } catch (e) {
    console.error("Failed with gemini-2.0-flash-exp:", e.message);
  }
}

check();
