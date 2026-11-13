import { GoogleGenerativeAI } from '@google/generative-ai';
import dotenv from 'dotenv';
dotenv.config();

const genAI = new GoogleGenerativeAI(process.env.GEMINI_API_KEY);

async function listModels() {
  try {
    // Note: The SDK might not have a direct listModels but we can try to fetch them via the REST API or just guess
    console.log("Testing gemini-1.5-flash-latest...");
    const model = genAI.getGenerativeModel({ model: "gemini-1.5-flash-latest" });
    const result = await model.generateContent("hello");
    console.log("Success with gemini-1.5-flash-latest:", result.response.text());
  } catch (e) {
    console.error("Failed with gemini-1.5-flash-latest:", e.message);
    
    try {
      console.log("Testing gemini-pro...");
      const model = genAI.getGenerativeModel({ model: "gemini-pro" });
      const result = await model.generateContent("hello");
      console.log("Success with gemini-pro:", result.response.text());
    } catch (e2) {
       console.error("Failed with gemini-pro:", e2.message);
    }
  }
}

listModels();
