import { describe, it, expect, beforeEach } from "vitest"

// Mock Clarity contract functions for testing
const mockClarityContract = {
  interpreters: new Map(),
  interpreterByPrincipal: new Map(),
  certificationLevels: new Map([
    [1, { name: "Basic Interpreter", requirements: "High school diploma, basic ASL proficiency test", validYears: 2 }],
    [
      2,
      {
        name: "Certified Interpreter",
        requirements: "Associate degree or equivalent, intermediate ASL certification",
        validYears: 3,
      },
    ],
    [
      3,
      {
        name: "Professional Interpreter",
        requirements: "Bachelor's degree, advanced ASL certification, 100+ hours experience",
        validYears: 4,
      },
    ],
    [
      4,
      {
        name: "Specialist Interpreter",
        requirements: "Specialized training in medical/legal/educational interpretation",
        validYears: 4,
      },
    ],
    [
      5,
      {
        name: "Master Interpreter",
        requirements: "Master's degree, 5+ years experience, mentor certification",
        validYears: 5,
      },
    ],
  ]),
  nextInterpreterId: 1,
  currentTime: Date.now(),
  
  registerInterpreter(name, email, phone, certificationLevel, specializations, sender) {
    if (!name || name.length === 0) return { error: "ERR-INVALID-INPUT" }
    if (!email || email.length === 0) return { error: "ERR-INVALID-INPUT" }
    if (certificationLevel < 1 || certificationLevel > 5) return { error: "ERR-INVALID-CERTIFICATION-LEVEL" }
    if (this.interpreterByPrincipal.has(sender)) return { error: "ERR-INTERPRETER-EXISTS" }
    
    const interpreterId = this.nextInterpreterId++
    const certInfo = this.certificationLevels.get(certificationLevel)
    const expiryDate = this.currentTime + certInfo.validYears * 31536000 * 1000
    
    const interpreter = {
      principal: sender,
      name,
      email,
      phone,
      certificationLevel,
      specializations,
      certificationDate: this.currentTime,
      expiryDate,
      status: "active",
      createdAt: this.currentTime,
      updatedAt: this.currentTime,
    }
    
    this.interpreters.set(interpreterId, interpreter)
    this.interpreterByPrincipal.set(sender, interpreterId)
    
    return { ok: interpreterId }
  },
  
  getInterpreterByPrincipal(principal) {
    const interpreterId = this.interpreterByPrincipal.get(principal)
    if (!interpreterId) return null
    return this.interpreters.get(interpreterId)
  },
  
  isCertificationValid(principal) {
    const interpreter = this.getInterpreterByPrincipal(principal)
    if (!interpreter) return false
    return interpreter.expiryDate > this.currentTime && interpreter.status === "active"
  },
  
  renewCertification(newCertificationLevel, sender) {
    const interpreter = this.getInterpreterByPrincipal(sender)
    if (!interpreter) return { error: "ERR-INTERPRETER-NOT-FOUND" }
    if (newCertificationLevel < 1 || newCertificationLevel > 5) return { error: "ERR-INVALID-CERTIFICATION-LEVEL" }
    
    const certInfo = this.certificationLevels.get(newCertificationLevel)
    const newExpiryDate = this.currentTime + certInfo.validYears * 31536000 * 1000
    
    interpreter.certificationLevel = newCertificationLevel
    interpreter.certificationDate = this.currentTime
    interpreter.expiryDate = newExpiryDate
    interpreter.status = "active"
    interpreter.updatedAt = this.currentTime
    
    return { ok: true }
  },
}

describe("Interpreter Certification Contract", () => {
  beforeEach(() => {
    // Reset contract state
    mockClarityContract.interpreters.clear()
    mockClarityContract.interpreterByPrincipal.clear()
    mockClarityContract.nextInterpreterId = 1
    mockClarityContract.currentTime = Date.now()
  })
  
  describe("registerInterpreter", () => {
    it("should successfully register a new interpreter", () => {
      const result = mockClarityContract.registerInterpreter(
          "John Doe",
          "john@example.com",
          "555-1234",
          3,
          ["medical", "legal"],
          "interpreter1",
      )
      
      expect(result.ok).toBe(1)
      
      const interpreter = mockClarityContract.getInterpreterByPrincipal("interpreter1")
      expect(interpreter.name).toBe("John Doe")
      expect(interpreter.certificationLevel).toBe(3)
      expect(interpreter.specializations).toEqual(["medical", "legal"])
    })
    
    it("should reject registration with invalid name", () => {
      const result = mockClarityContract.registerInterpreter(
          "",
          "john@example.com",
          "555-1234",
          3,
          ["medical"],
          "interpreter1",
      )
      
      expect(result.error).toBe("ERR-INVALID-INPUT")
    })
    
    it("should reject registration with invalid certification level", () => {
      const result = mockClarityContract.registerInterpreter(
          "John Doe",
          "john@example.com",
          "555-1234",
          6,
          ["medical"],
          "interpreter1",
      )
      
      expect(result.error).toBe("ERR-INVALID-CERTIFICATION-LEVEL")
    })
    
    it("should reject duplicate interpreter registration", () => {
      mockClarityContract.registerInterpreter(
          "John Doe",
          "john@example.com",
          "555-1234",
          3,
          ["medical"],
          "interpreter1",
      )
      
      const result = mockClarityContract.registerInterpreter(
          "Jane Doe",
          "jane@example.com",
          "555-5678",
          2,
          ["educational"],
          "interpreter1",
      )
      
      expect(result.error).toBe("ERR-INTERPRETER-EXISTS")
    })
  })
  
  describe("certification validation", () => {
    it("should validate active certification", () => {
      mockClarityContract.registerInterpreter(
          "John Doe",
          "john@example.com",
          "555-1234",
          3,
          ["medical"],
          "interpreter1",
      )
      
      const isValid = mockClarityContract.isCertificationValid("interpreter1")
      expect(isValid).toBe(true)
    })
    
    it("should invalidate expired certification", () => {
      mockClarityContract.registerInterpreter(
          "John Doe",
          "john@example.com",
          "555-1234",
          3,
          ["medical"],
          "interpreter1",
      )
      
      // Simulate time passing beyond expiry
      const interpreter = mockClarityContract.getInterpreterByPrincipal("interpreter1")
      interpreter.expiryDate = mockClarityContract.currentTime - 1000
      
      const isValid = mockClarityContract.isCertificationValid("interpreter1")
      expect(isValid).toBe(false)
    })
  })
  
  describe("renewCertification", () => {
    it("should successfully renew certification", () => {
      mockClarityContract.registerInterpreter(
          "John Doe",
          "john@example.com",
          "555-1234",
          2,
          ["medical"],
          "interpreter1",
      )
      
      const result = mockClarityContract.renewCertification(4, "interpreter1")
      expect(result.ok).toBe(true)
      
      const interpreter = mockClarityContract.getInterpreterByPrincipal("interpreter1")
      expect(interpreter.certificationLevel).toBe(4)
    })
    
    it("should reject renewal for non-existent interpreter", () => {
      const result = mockClarityContract.renewCertification(3, "nonexistent")
      expect(result.error).toBe("ERR-INTERPRETER-NOT-FOUND")
    })
  })
})
