import { GoogleGenerativeAI } from '@google/generative-ai';
import dotenv from 'dotenv';
dotenv.config();

// Try to use v1 instead of v1beta
const genAI = new GoogleGenerativeAI(process.env.GEMINI_API_KEY);

async function check() {
  try {
    console.log("Testing gemini-1.5-flash with v1...");
    // The SDK version I'm seeing might not support passing the version in the constructor easily if it's old
    // but we can try to see if there's an option
    const model = genAI.getGenerativeModel({ model: "gemini-1.5-flash" }, { apiVersion: 'v1' });
    const result = await model.generateContent("hello");
    console.log("Success with gemini-1.5-flash (v1):", result.response.text());
  } catch (e) {
    console.error("Failed with gemini-1.5-flash (v1):", e.message);
  }
}

check();
